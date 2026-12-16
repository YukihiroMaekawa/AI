# frozen_string_literal: true

# 在庫廃棄の履歴（理由別の数量と直近の廃棄）
class AiAssistant::Tools::StockDisposals < AiAssistant::Tools::Base
  def self.definition
    {
      name: "stock_disposals",
      description: "在庫廃棄の履歴（理由別の数量と直近の廃棄）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    disposals = StockDisposal.includes(:disposal_reason, stock: { product_variant: :product })
                             .order(created_at: :desc, id: :desc)
    {
      total_quantity: disposals.sum(:quantity),
      quantities_by_reason: StockDisposal.joins(:disposal_reason)
                                         .group("disposal_reasons.name").sum(:quantity),
      disposals: disposals.limit(LIMIT).map do |disposal|
        {
          sku: disposal.stock.product_variant.sku,
          product_name: disposal.stock.product_variant.product_name,
          lot_number: disposal.stock.lot_number,
          quantity: disposal.quantity,
          reason_label: disposal.disposal_reason.name,
          disposed_on: disposal.created_at.to_date.iso8601
        }
      end
    }
  end
end
