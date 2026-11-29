# frozen_string_literal: true

# 出庫処理（US-8）。
# 引当済みの注文について、引当明細の数量だけ在庫を減らし、
# 引当明細を削除して注文を「出荷済」にする。
# 検品が完了していない注文は出庫できない。
class OrderShipper
  class Error < StandardError; end
  class NotAllocated < Error; end
  class NotInspected < Error; end
  class InsufficientStock < Error; end

  def initialize(order)
    @order = order
  end

  def ship!
    raise NotAllocated, "引当済みの注文のみ出庫できます" unless @order.status == "allocated"

    allocations = @order.allocations.includes(:stock)
    if allocations.any? { |alloc| alloc.inspected_at.nil? }
      raise NotInspected, "検品が完了していない明細があります"
    end

    Order.transaction do
      allocations.each do |alloc|
        stock = alloc.stock
        stock.lock!
        if stock.quantity < alloc.quantity
          raise InsufficientStock, "在庫が不足しています（#{stock.product.code}）"
        end

        stock.update!(quantity: stock.quantity - alloc.quantity,
                      allocated_quantity: stock.allocated_quantity - alloc.quantity)
      end
      Allocation.where(order_line: @order.order_lines).destroy_all
      @order.update!(status: "shipped")
    end
    @order
  end
end
