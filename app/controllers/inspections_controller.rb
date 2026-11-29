# frozen_string_literal: true

# 検品は箱（伝票）単位で行う
class InspectionsController < ApplicationController
  before_action :set_box
  before_action :require_packed_order

  def show
    render inertia: "orders/inspection", props: { inspection: inspection_data }
  end

  # 伝票QRと棚QR（または手入力コード）を照合する。JSONで結果を返す。
  def check
    result = InspectionVerifier.new(@box).verify(params[:slip_code], params[:shelf_code])
    render json: result.merge(inspection: inspection_data)
  end

  private

  def set_box
    @box = ShipmentBox.find(params[:id])
    @order = @box.order
  end

  def require_packed_order
    return if @order.packed? || @order.shipped?

    redirect_to packings_path, inertia: { errors: { base: "検品は箱割り済みの注文のみ可能です" } }
  end

  def inspection_data
    lines = @box.items.includes(allocation: { stock: [ :product, { shelf: :location } ] }).map { |item|
              alloc = item.allocation
              serializer = AllocationSerializer.new(alloc)
              serializer.base.merge(
                quantity: item.quantity,
                allocation_id: alloc.id,
                product_code: serializer.product_code,
                product_name: serializer.product_name,
                inspected: serializer.inspected
              )
            }
    order_fields = OrderSerializer.new(@order).base.slice(:order_number)
    {
      box_id: @box.id,
      order_id: @order.id,
      **order_fields,
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      lines: lines,
      completed: lines.all? { |line| line[:inspected] }
    }
  end
end
