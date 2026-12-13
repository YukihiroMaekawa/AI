# frozen_string_literal: true

# 返品履歴の要約（理由別の件数と直近の返品。在庫戻しの状況も含む）
class AiAssistant::Tools::RecentReturns < AiAssistant::Tools::Base
  def self.definition
    {
      name: "recent_returns",
      description: "返品履歴の要約（理由別の件数と直近の返品。在庫戻しの状況も含む）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    returns = ShipmentReturn
              .includes(:return_reason,
                        shipment_box: [ :order, { items: { allocation: { order_line: :order } } } ])
              .recent
    {
      total_count: returns.count,
      restocked_count: returns.where.not(restocked_at: nil).count,
      counts_by_reason: ShipmentReturn.joins(:return_reason)
                                      .group("return_reasons.name").count,
      returns: returns.limit(LIMIT).map do |shipment_return|
        box = shipment_return.shipment_box
        {
          slip_number: box.slip_number,
          order_numbers: box.order_numbers,
          reason_label: shipment_return.return_reason.name,
          returned_on: shipment_return.created_at.to_date.iso8601,
          restocked: shipment_return.restocked?
        }
      end
    }
  end
end
