# frozen_string_literal: true

# 注文に対する在庫引当。
# ロケーションコード・棚コードの若い順に、引当可能数（在庫数 − 引当済み数）から按分する。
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

  def initialize(order)
    @order = order
  end

  # 引当予定の内訳を返す（保存はしない）。
  # [{ stock:, stock_quantity:, allocated_quantity:, available_quantity:, take: }, ...]
  def plan
    stocks = @order.product.stocks
              .includes(shelf: :location)
              .joins(shelf: :location)
              .order("locations.code", "shelves.code")
    allocated_by_stock = Allocation.where(stock_id: stocks.map(&:id)).group(:stock_id).sum(:quantity)

    remaining = @order.quantity
    stocks.map do |stock|
      allocated = allocated_by_stock[stock.id] || 0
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

  def total_available
    plan.sum { |row| [ row[:available_quantity], 0 ].max }
  end

  def sufficient?
    total_available >= @order.quantity
  end

  def allocate!
    raise InvalidStatus, "未出荷の注文のみ引当できます" unless @order.status == "pending"

    rows = plan
    available = rows.sum { |row| [ row[:available_quantity], 0 ].max }
    if available < @order.quantity
      raise InsufficientStock.new(required: @order.quantity, available: available)
    end

    Order.transaction do
      rows.each do |row|
        next if row[:take] <= 0
        Allocation.create!(order: @order, stock: row[:stock], quantity: row[:take])
      end
      @order.update!(status: "allocated")
      @order.generate_slip_number!
    end
    @order
  end

  def release!
    raise InvalidStatus, "引当済みの注文のみ取り消せます" unless @order.status == "allocated"

    Order.transaction do
      @order.allocations.destroy_all
      @order.update!(status: "pending")
    end
    @order
  end
end
