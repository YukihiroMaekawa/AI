# frozen_string_literal: true

# 直近の出荷（出庫済みの箱＝伝票単位。出荷日時の新しい順）
class AiAssistant::Tools::RecentShipments < AiAssistant::Tools::Base
  def self.definition
    {
      name: "recent_shipments",
      description: "直近の出荷（出庫済みの伝票と注文番号・配送業者・出荷日時）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    boxes = ShipmentBox.where(status: %w[shipped returned])
                       .where.not(shipped_at: nil)
                       .includes(:order, items: { allocation: { order_line: :order } })
                       .order(shipped_at: :desc, id: :desc)
    {
      shipped_today_count: ShipmentBox.where(shipped_at: Date.current.all_day).count,
      shipments: boxes.limit(LIMIT).map do |box|
        {
          slip_number: box.slip_number,
          order_numbers: box.order_numbers,
          delivery_type_label: box.delivery_type_label,
          carrier_label: box.order.carrier_label,
          status_label: box.status_label,
          shipped_at: box.shipped_at.iso8601
        }
      end
    }
  end
end
