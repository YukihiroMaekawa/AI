# frozen_string_literal: true

# 注文に対する在庫引当（注文明細ごと）。
# ロケーションコード・棚コードの若い順に、引当可能数（在庫数 − 引当済み数）から按分する。
# 全明細が引当可能なときだけ引当する（部分引当はしない）。
# 引当では在庫数を減らさず、引当明細（allocations）を作る。在庫の減算は出庫処理で行う。
class OrderAllocator
  class InsufficientStock < StandardError
    attr_reader :required, :available

    def initialize(required:, available:)
      @required = required
      @available = available
      super("在庫が不足しています（必要数: #{required}、引当可能数: #{available}）")
    end
  end

  class InvalidStatus < StandardError; end
  class WarehouseRequired < StandardError; end

  # warehouse: 引当対象の倉庫（省略時は注文に設定済みの倉庫）。
  # 1注文の引当は単一倉庫内のみで、倉庫を跨いだ引当はしない。
  def initialize(order, warehouse: nil)
    @order = order
    @warehouse = warehouse || order.warehouse
  end

  attr_reader :warehouse

  # 在庫1件の引当可能数の丸め（マイナスは0）。plans の合計と
  # availability_summaries の集計で共有するルール。
  def self.clamped_available(stock)
    [ stock.available_quantity, 0 ].max
  end

  # 一覧表示用: 複数注文分の「引当可能数の合計」と「充足可否」を、在庫を
  # まとめて読み込んで計算する（plans のような按分内訳は作らない）。
  # 商品ごとの合計は plans と同じルール（在庫ごとに丸めて合計）で出すため、
  # 表示結果は plans を注文ごとに実行した場合と一致する。
  # 戻り値: { order_id => { total_available:, sufficient: } }
  def self.availability_summaries(orders, warehouse:)
    lines_by_order = orders.to_h { |order| [ order.id, order.order_lines ] }
    product_ids = lines_by_order.values.flat_map { |lines| lines.map(&:product_id) }.uniq
    totals = available_totals(product_ids, warehouse)
    lines_by_order.transform_values do |lines|
      {
        total_available: lines.sum { |line| totals[line.product_id] },
        sufficient: lines.all? { |line| totals[line.product_id] >= line.quantity }
      }
    end
  end

  # 商品ごとの「引当可能数の合計」。対象商品の在庫を1クエリで読み込む。
  def self.available_totals(product_ids, warehouse)
    return Hash.new(0) if warehouse.nil? || product_ids.empty?

    stocks = Stock.joins(shelf: :location)
                  .where(product_id: product_ids, locations: { warehouse_id: warehouse.id })
    stocks.each_with_object(Hash.new(0)) do |stock, totals|
      totals[stock.product_id] += clamped_available(stock)
    end
  end
  private_class_method :available_totals

  # 明細1件の引当予定内訳（保存はしない）。
  # [{ stock:, stock_quantity:, allocated_quantity:, available_quantity:, take: }, ...]
  def plan_for(line)
    return [] if @warehouse.nil?

    stocks = line.product.stocks
              .includes(shelf: :location)
              .joins(shelf: :location)
              .where(locations: { warehouse_id: @warehouse.id })
              .order("locations.code", "shelves.code")

    remaining = line.quantity
    stocks.map do |stock|
      allocated = stock.allocated_quantity
      available = stock.quantity - allocated
      take = [ [ available, 0 ].max, remaining ].min
      remaining -= take
      {
        stock: stock,
        stock_quantity: stock.quantity,
        allocated_quantity: allocated,
        available_quantity: available,
        take: take
      }
    end
  end

  # 全明細のプラン: [{ line:, rows:, total_available:, sufficient: }, ...]
  def plans
    @order.order_lines.map do |line|
      rows = plan_for(line)
      available = rows.sum { |row| self.class.clamped_available(row[:stock]) }
      { line: line, rows: rows, total_available: available, sufficient: available >= line.quantity }
    end
  end

  def sufficient?
    plans.all? { |plan| plan[:sufficient] }
  end

  def allocate!
    raise InvalidStatus, "未出荷の注文のみ引当できます" unless @order.pending?
    raise WarehouseRequired, "引当する倉庫を指定してください" if @warehouse.nil?

    line_plans = plans
    shortage = line_plans.find { |plan| !plan[:sufficient] }
    if shortage
      raise InsufficientStock.new(required: shortage[:line].quantity, available: shortage[:total_available])
    end

    Order.transaction do
      line_plans.each do |plan|
        plan[:rows].each do |row|
          next if row[:take] <= 0
          stock = row[:stock]
          Allocation.create!(order_line: plan[:line], stock: stock, quantity: row[:take])
          stock.update!(allocated_quantity: stock.allocated_quantity + row[:take])
        end
      end
      @order.update!(status: "allocated", warehouse: @warehouse)
      @order.generate_slip_number!
    end
    @order
  end

  def release!
    raise InvalidStatus, "引当済みの注文のみ取り消せます" unless @order.allocated?

    Order.transaction do
      @order.allocations.includes(:stock).each do |alloc|
        stock = alloc.stock
        stock.update!(allocated_quantity: stock.allocated_quantity - alloc.quantity)
      end
      Allocation.where(order_line: @order.order_lines).destroy_all
      @order.update!(status: "pending", warehouse: nil)
    end
    @order
  end
end
