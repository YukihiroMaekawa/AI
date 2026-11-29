# frozen_string_literal: true

class InspectionsController < InertiaController
  before_action :set_order
  before_action :require_allocated

  def show
    render inertia: "orders/inspection", props: { inspection: inspection_data }
  end

  # QRコード（または手入力コード）を照合する。JSONで結果を返す。
  def check
    result = verify_code(params[:code].to_s.strip)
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

  def verify_code(code)
    parts = code.split(":")
    unless parts.size == 6 && parts[0] == "CHK1"
      return { result: "ng", message: "QRコードの形式が正しくありません" }
    end

    _tag, order_number, product_code, location_code, shelf_code, allocation_id = parts

    if order_number != @order.order_number
      return { result: "ng", message: "別の注文のQRコードです" }
    end

    allocation = @order.allocations.find_by(id: allocation_id)
    if allocation.nil?
      return { result: "ng", message: "この注文の引当明細にないQRコードです" }
    end

    stock = allocation.stock
    if stock.product.code != product_code ||
       stock.shelf.location.code != location_code ||
       stock.shelf.code != shelf_code
      return { result: "ng", message: "ロケーション・棚または商品が一致しません" }
    end

    allocation.update!(inspected_at: Time.current) if allocation.inspected_at.nil?
    { result: "ok", message: "検品OK: #{product_code} / #{location_code} 棚#{shelf_code}", allocation_id: allocation.id }
  end

  def inspection_data
    lines = @order.allocations.includes(stock: [ :product, { shelf: :location } ])
              .joins(stock: { shelf: :location })
              .order("locations.code", "shelves.code")
              .map { |alloc|
                stock = alloc.stock
                {
                  allocation_id: alloc.id,
                  product_code: stock.product.code,
                  product_name: stock.product.name,
                  location_label: "#{stock.shelf.location.code} #{stock.shelf.location.name}",
                  shelf_label: "棚#{stock.shelf.code}",
                  quantity: alloc.quantity,
                  inspected: alloc.inspected_at.present?
                }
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
