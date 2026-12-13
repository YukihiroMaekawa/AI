# frozen_string_literal: true

# 注文番号を指定して注文の明細まで照会する
class AiAssistantTools::OrderDetail < AiAssistantTools::Base
  def self.definition
    {
      name: "order_detail",
      description: "注文番号を指定して注文の明細まで照会する",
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
    order = Order.includes(:customer, order_lines: :product, warehouse: []).find_by(order_number: order_number)
    return { error: "注文が見つかりません: #{order_number}" } unless order

    order_summary(order).merge(
      recipient_address: order.recipient_address,
      carrier: order.carrier,
      warehouse_code: order.warehouse&.code,
      overdue: order.overdue?,
      lines: order.order_lines.map do |line|
        { product_code: line.product.code, product_name: line.product.name, quantity: line.quantity }
      end
    )
  end
end
