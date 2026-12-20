# frozen_string_literal: true

# 欠品シミュレーション。未引当（pending）の注文を配送予定日の早い順に
# 処理し、全倉庫合計の引当可能数 → 入庫予定（入庫予定日の早い順）の順に
# 割り当てて、注文ごとに賄えるかどうかを判定する。
#
# - 引当可能: 現在庫だけで賄える
# - 入庫予定で賄える: 入庫予定を足せば賄える。賄える入庫予定日
#   （使った入庫予定のうち最も遅い日）と、配送予定日に間に合うかも出す
# - 欠品: 入庫予定を足しても足りない。不足する商品と数量を出す
#
# 割り当ては注文単位で全か無か（実際の引当と同じ）。欠品になる注文は
# 在庫・入庫予定を消費しないため、後続の小さい注文が賄える場合がある。
# 期限切れ在庫は引当可能数（Stock#allocatable_quantity）の定義どおり含めない。
class Orders::ShortageSimulator
  def initialize(orders: nil)
    @orders = orders
  end

  # シミュレーションを実行して結果を永続化し、実行レコードを返す
  def call(batch_run:, trigger:)
    judgments = simulate
    run = nil
    ShortageSimulationRun.transaction do
      run = ShortageSimulationRun.create!(
        batch_run: batch_run,
        trigger: trigger,
        executed_at: Time.current,
        orders_count: judgments.size,
        allocatable_count: judgments.count { |j| j[:status] == "allocatable" },
        inbound_covered_count: judgments.count { |j| j[:status] == "inbound_covered" },
        shortage_count: judgments.count { |j| j[:status] == "shortage" }
      )
      judgments.each do |judgment|
        run.results.create!(judgment.except(:order).merge(order: judgment[:order]))
      end
    end
    run
  end

  # 判定結果の配列（配送予定日順）。永続化はしない
  def simulate
    # 販売用商品CDごとの全倉庫合計の引当可能数（定義は Stock が正）
    stock_pool = Stock.allocatable_totals_by_product_variant
    inbound_pool = build_inbound_pool
    judgments = []
    each_target_order { |order| judgments << judge(order, stock_pool, inbound_pool) }
    judgments
  end

  private

  # 配送予定日順のまま、注文と明細を一定件数ずつ読み込む
  # （全注文を一度にメモリへ載せない）。順序はID一覧で確定させる
  BATCH_SIZE = 100

  def each_target_order
    scope = (@orders || Order.pending).with_inventory_lines
    scope.in_delivery_order.pluck(:id).each_slice(BATCH_SIZE) do |ids|
      orders_by_id = Order.where(id: ids)
                          .select(:id, :order_number, :delivery_date)
                          .includes(order_lines: { product_variant: [ :product, :product_registry ] })
                          .index_by(&:id)
      ids.each { |id| yield orders_by_id.fetch(id) }
    end
  end

  # SKUごとの入庫予定キュー（[入庫予定日, 数量] の配列、予定日の早い順）。
  # 入庫済みの予定は在庫に反映済みのため対象外
  def build_inbound_pool
    pool = Hash.new { |hash, key| hash[key] = [] }
    InboundSchedule.pending
                   .joins(:inbound_schedule_lines)
                   .order(:scheduled_date, :id)
                   .pluck("inbound_schedule_lines.product_variant_id", :scheduled_date,
                          "inbound_schedule_lines.quantity")
                   .each do |product_variant_id, scheduled_date, quantity|
      pool[product_variant_id] << [ scheduled_date, quantity ]
    end
    pool
  end

  def judge(order, stock_pool, inbound_pool)
    shortages = order.inventory_managed_lines.filter_map do |line|
      available = stock_pool[line.product_variant_id] + inbound_total(inbound_pool[line.product_variant_id])
      next if available >= line.quantity

      {
        "sales_code" => line.product_variant.sales_code,
        "product_name" => line.product_variant.product_name,
        "required_quantity" => line.quantity,
        "shortage_quantity" => line.quantity - available
      }
    end
    base = { order: order, order_number: order.order_number, delivery_date: order.delivery_date }
    return base.merge(status: "shortage", available_date: nil, in_time: nil, shortages: shortages) if shortages.any?

    available_date = consume(order, stock_pool, inbound_pool)
    return base.merge(status: "allocatable", available_date: nil, in_time: nil, shortages: []) if available_date.nil?

    base.merge(status: "inbound_covered", available_date: available_date,
               in_time: available_date <= order.delivery_date, shortages: [])
  end

  # 全明細を在庫 → 入庫予定の順に消費する。入庫予定を使った場合は
  # 使ったうち最も遅い入庫予定日を、現在庫だけで賄えた場合は nil を返す
  def consume(order, stock_pool, inbound_pool)
    latest_inbound_date = nil
    order.inventory_managed_lines.each do |line|
      remaining = line.quantity
      from_stock = [ stock_pool[line.product_variant_id], remaining ].min
      stock_pool[line.product_variant_id] -= from_stock
      remaining -= from_stock
      next if remaining.zero?

      date = consume_inbound(inbound_pool[line.product_variant_id], remaining)
      latest_inbound_date = [ latest_inbound_date, date ].compact.max
    end
    latest_inbound_date
  end

  def consume_inbound(queue, quantity)
    remaining = quantity
    latest_date = nil
    while remaining.positive?
      scheduled_date, available = queue.first
      taken = [ available, remaining ].min
      remaining -= taken
      latest_date = scheduled_date
      if taken == available
        queue.shift
        next
      end

      queue[0] = [ scheduled_date, available - taken ]
    end
    latest_date
  end

  def inbound_total(queue)
    queue.sum { |_date, quantity| quantity }
  end
end
