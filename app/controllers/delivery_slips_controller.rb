# frozen_string_literal: true

# 配送伝票は箱（伝票）単位で表示・出力する
class DeliverySlipsController < ApplicationController
  include ShipmentBoxLookup

  def show
    render inertia: "orders/delivery_slip", props: { slip: ShipmentBoxSerializer.new(@box).slip }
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
end
