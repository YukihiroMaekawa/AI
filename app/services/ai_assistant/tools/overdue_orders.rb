# frozen_string_literal: true

# 配送予定日を過ぎても未出荷の遅延注文の一覧
class AiAssistant::Tools::OverdueOrders < AiAssistant::Tools::Base
  def self.definition
    {
      name: "overdue_orders",
      description: "配送予定日を過ぎても未出荷の遅延注文の一覧",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    {
      orders: Order.overdue.includes(:customer, order_lines: { product_variant: :product }).limit(LIMIT).map do |order|
        order_summary(order).merge(days_overdue: order.days_overdue)
      end
    }
  end
end
