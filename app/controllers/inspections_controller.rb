# frozen_string_literal: true

class InspectionsController < ApplicationController
  before_action :set_order
  before_action :require_allocated

  def show
    render inertia: "orders/inspection", props: { inspection: inspection_data }
  end

  # QRコード（または手入力コード）を照合する。JSONで結果を返す。
  def check
    result = InspectionVerifier.new(@order).verify(params[:code])
    render json: result.merge(inspection: inspection_data)
  end

  private

  def set_order
    @order = Order.find(params[:id])
  end

  def require_allocated
    return if %w[allocated shipped].include?(@order.status)

    redirect_to orders_path, inertia: { errors: { base: "検品は引当済みの注文のみ可能です" } }
  end

  def inspection_data
    lines = @order.allocations.ordered.map { |alloc|
              serializer = AllocationSerializer.new(alloc)
              serializer.base.merge(
                allocation_id: alloc.id,
                product_code: serializer.product_code,
                product_name: serializer.product_name,
                inspected: serializer.inspected
              )
            }
    {
      order_id: @order.id,
      order_number: @order.order_number,
      slip_number: @order.slip_number,
      lines: lines,
      completed: lines.all? { |line| line[:inspected] }
    }
  end
end
