# frozen_string_literal: true

# 注文の引当取消。引当明細を削除し、在庫の引当済み数を戻して
# 注文を未出荷に戻す。
class Orders::OrderAllocator
  class Release
    def initialize(order)
      @order = order
    end

    def call
      Order.transaction do
        # 状態確認は注文行をロックしてから行う（同時取消の二重実行防止）
        @order.lock!
        raise InvalidStatus, "引当済みの注文のみ取り消せます" unless @order.allocated?

        # 在庫行は id 順にロックし、同時実行時のデッドロックを避ける
        allocations = @order.allocations.includes(:stock).to_a
        allocations.sort_by { |alloc| alloc.stock_id }.each do |alloc|
          stock = alloc.stock
          stock.lock!
          stock.update!(allocated_quantity: stock.allocated_quantity - alloc.quantity)
        end
        Allocation.where(order_line: @order.order_lines).destroy_all
        @order.update!(status: "pending", warehouse: nil)
        Webhooks::Dispatcher.dispatch_event("allocation.released", @order)
      end
      @order
    end
  end
end
