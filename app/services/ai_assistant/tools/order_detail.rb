# frozen_string_literal: true

# 注文番号を指定して注文の明細まで照会する
class AiAssistant::Tools::OrderDetail < AiAssistant::Tools::Base
  def self.definition
    {
      name: "order_detail",
      description: "注文番号を指定して注文の明細と金額（単価・明細金額・税込合計）まで照会する",
      parameters: {
        type: "OBJECT",
        properties: {
          order_number: { type: "STRING", description: "注文番号" }
        },
        required: [ "order_number" ]
      }
    }
  end

  def call
    order_number = args["order_number"]
    order = Order.includes(:customer, order_lines: { product_variant: :product }, warehouse: []).find_by(order_number: order_number)
    return { error: "注文が見つかりません: #{order_number}" } unless order

    order_summary(order).merge(
      recipient_address: order.recipient_address,
      carrier: order.carrier,
      payment_method: order.payment_method,
      payment_method_label: order.payment_method_label,
      payment_status: order.payment_status,
      payment_status_label: order.card_payment_status_label,
      order_payment_amount: order.order_payment&.amount,
      order_payment_received_at: order.order_payment&.received_at&.in_time_zone&.iso8601,
      warehouse_code: order.warehouse&.code,
      overdue: order.overdue?,
      subtotal: order.subtotal,
      tax_total: order.tax_total,
      discount_total: order.discount_total,
      lines: order.order_lines.map do |line|
        { sales_code: line.product_variant.sales_code, product_name: line.product_variant.product_name,
          quantity: line.quantity, unit_price: line.unit_price,
          tax_rate: line.tax_rate, amount: line.amount,
          coupon_code: line.coupon_code,
          coupon_discount_amount: line.coupon_discount_amount }
      end
    )
  end
end
