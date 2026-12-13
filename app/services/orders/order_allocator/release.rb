# frozen_string_literal: true

# 注文の引当取消。引当明細を削除し、在庫の引当済み数を戻して
# 注文を未出荷に戻す。
class Orders::OrderAllocator
  class Release
    def initialize(order)
      @order = order
    end

    def call
      raise InvalidStatus, "引当済みの注文のみ取り消せます" unless @order.allocated?

      Order.transaction do
        @order.allocations.includes(:stock).each do |alloc|
          stock = alloc.stock
          stock.lock!
          stock.update!(allocated_quantity: stock.allocated_quantity - alloc.quantity)
        end
        Allocation.where(order_line: @order.order_lines).destroy_all
        @order.update!(status: "pending", warehouse: nil)
      end
      Webhooks::Dispatcher.dispatch_event("allocation.released", @order)
      @order
    end
  end
end
