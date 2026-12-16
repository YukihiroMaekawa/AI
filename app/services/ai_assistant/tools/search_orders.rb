# frozen_string_literal: true

# 注文をステータスや注文番号・配送先氏名で照会する
class AiAssistant::Tools::SearchOrders < AiAssistant::Tools::Base
  def self.definition
    {
      name: "search_orders",
      description: "注文をステータスや注文番号・配送先氏名で照会する（配送予定日の早い順）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: status_description(Order::STATUSES) },
          keyword: { type: "STRING", description: "注文番号または配送先氏名の一部" }
        }
      }
    }
  end

  def call
    status = args["status"]
    keyword = args["keyword"]
    if (error = invalid_status_error(status, Order::STATUSES))
      return error
    end

    orders = Order.includes(:customer, order_lines: { product_variant: :product }).order(:delivery_date, :id)
    orders = orders.where(status: status) if status.present?
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      orders = orders.where(
        "order_number ILIKE :pattern OR recipient_name ILIKE :pattern", pattern: pattern
      )
    end
    { orders: orders.limit(LIMIT).map { |order| order_summary(order) } }
  end
end
