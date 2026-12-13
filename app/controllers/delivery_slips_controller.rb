# frozen_string_literal: true

# 配送伝票は箱（伝票）単位で表示・出力する
class DeliverySlipsController < ApplicationController
  include ShipmentBoxLookup

  def show
    render inertia: "orders/delivery_slip", props: { slip: slip_data }
  end

  def pdf
    send_data Shipping::DeliverySlipPdf.new(@box).render,
              filename: "delivery_slip_#{@box.slip_number}.pdf",
              type: "application/pdf",
              disposition: "attachment"
  end

  private

  def packed_order_required_message
    "配送伝票は箱割り済みの注文のみ表示できます"
  end

  def slip_data
    order_fields = OrderSerializer.new(@order).base.slice(
      :order_number, :carrier_label, :recipient_name, :recipient_address, :recipient_phone, :delivery_date
    )
    {
      box_id: @box.id,
      order_id: @order.id,
      order_numbers_label: @box.order_numbers.join("、"),
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      handling_labels: @box.handling_labels,
      **order_fields,
      lines: BoxLinesSerializer.new(@box).lines { |_item, alloc, serializer|
        {
          product_code: serializer.product_code,
          product_name: serializer.product_name,
          handling_labels: alloc.stock.product.handling_labels,
          qr_svg: QrCodeSvg.call(alloc.qr_payload, module_size: 3)
        }
      }
    }
  end
end
