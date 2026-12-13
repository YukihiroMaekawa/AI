# frozen_string_literal: true

# 発注の一覧（発注日の新しい順）
class AiAssistant::Tools::PurchaseOrders < AiAssistant::Tools::Base
  def self.definition
    {
      name: "purchase_orders",
      description: "発注の一覧（発注日の新しい順）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: status_description(PurchaseOrder::STATUSES) }
        }
      }
    }
  end

  def call
    status = args["status"]
    if (error = invalid_status_error(status, PurchaseOrder::STATUSES))
      return error
    end

    orders = PurchaseOrder.includes(:supplier, :warehouse, :purchase_order_lines)
                          .order(order_date: :desc, id: :desc)
    orders = orders.where(status: status) if status.present?
    {
      purchase_orders: orders.limit(LIMIT).map do |order|
        {
          order_number: order.order_number,
          supplier_name: order.supplier.name,
          warehouse_code: order.warehouse.code,
          order_date: order.order_date.iso8601,
          desired_delivery_date: order.desired_delivery_date.iso8601,
          status_label: order.status_label,
          total_amount: order.total_amount
        }
      end
    }
  end
end
