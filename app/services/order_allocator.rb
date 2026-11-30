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
      available = stock.available_quantity
      take = [ stock.allocatable_quantity, remaining ].min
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
      available = rows.sum { |row| row[:stock].allocatable_quantity }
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
    end
    WebhookDispatcher.dispatch(
      event: "allocation.created",
      data: WebhookPayload.data_for("allocation.created", @order),
      subject_label: WebhookPayload.subject_label(@order)
    )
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
    WebhookDispatcher.dispatch(
      event: "allocation.released",
      data: WebhookPayload.data_for("allocation.released", @order),
      subject_label: WebhookPayload.subject_label(@order)
    )
    @order
  end
end
