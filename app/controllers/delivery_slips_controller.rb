# frozen_string_literal: true

require "rqrcode"

# 配送伝票は箱（伝票）単位で表示・出力する
class DeliverySlipsController < ApplicationController
  before_action :set_box
  before_action :require_packed_order

  def show
    render inertia: "orders/delivery_slip", props: { slip: slip_data }
  end

  def pdf
    send_data DeliverySlipPdf.new(@box).render,
              filename: "delivery_slip_#{@box.slip_number}.pdf",
              type: "application/pdf",
              disposition: "attachment"
  end

  private

  def set_box
    @box = ShipmentBox.find(params[:id])
    @order = @box.order
  end

  def require_packed_order
    return if @order.packed? || @order.shipped?

    redirect_to packings_path, inertia: { errors: { base: "配送伝票は箱割り済みの注文のみ表示できます" } }
  end

  def slip_data
    {
      box_id: @box.id,
      order_id: @order.id,
      order_number: @order.order_number,
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      carrier_label: @order.carrier_label,
      recipient_name: @order.recipient_name,
      recipient_address: @order.recipient_address,
      recipient_phone: @order.recipient_phone || "",
      delivery_date: @order.delivery_date&.iso8601,
      lines: @box.items.includes(allocation: { stock: [ :product, { shelf: :location } ] }).map { |item|
        alloc = item.allocation
        serializer = AllocationSerializer.new(alloc)
        serializer.base.merge(
          quantity: item.quantity,
          product_code: serializer.product_code,
          product_name: serializer.product_name,
          qr_svg: RQRCode::QRCode.new(alloc.qr_payload).as_svg(
            color: "000", shape_rendering: "crispEdges", module_size: 3,
            standalone: true, use_path: true
          )
        )
      }
    }
  end
end
