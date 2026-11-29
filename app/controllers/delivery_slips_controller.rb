# frozen_string_literal: true

require "rqrcode"

class DeliverySlipsController < ApplicationController
  before_action :set_order
  before_action :require_allocated

  def show
    render inertia: "orders/delivery_slip", props: { slip: slip_data }
  end

  def pdf
    send_data DeliverySlipPdf.new(@order).render,
              filename: "delivery_slip_#{@order.order_number}.pdf",
              type: "application/pdf",
              disposition: "attachment"
  end

  private

  def set_order
    @order = Order.find(params[:id])
  end

  def require_allocated
    return if %w[allocated shipped].include?(@order.status)

    redirect_to orders_path, inertia: { errors: { base: "配送伝票は引当済みの注文のみ表示できます" } }
  end

  def allocations
    @order.allocations.includes(stock: [ :product, { shelf: :location } ])
          .joins(stock: { shelf: :location })
          .order("locations.code", "shelves.code")
  end

  def slip_data
    {
      order_number: @order.order_number,
      slip_number: @order.slip_number,
      carrier_label: @order.carrier_label,
      recipient_name: @order.recipient_name,
      recipient_address: @order.recipient_address,
      recipient_phone: @order.recipient_phone || "",
      delivery_date: @order.delivery_date&.iso8601,
      order_id: @order.id,
      lines: allocations.map { |alloc|
        stock = alloc.stock
        {
          product_code: stock.product.code,
          product_name: stock.product.name,
          location_label: "#{stock.shelf.location.code} #{stock.shelf.location.name}",
          shelf_label: "棚#{stock.shelf.code}",
          quantity: alloc.quantity,
          qr_svg: RQRCode::QRCode.new(alloc.qr_payload).as_svg(
            color: "000", shape_rendering: "crispEdges", module_size: 3,
            standalone: true, use_path: true
          )
        }
      }
    }
  end
end
