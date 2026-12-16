# frozen_string_literal: true

# 滞留在庫（最終出荷から長く出荷されていない商品）の一覧
class AiAssistant::Tools::StagnantStock < AiAssistant::Tools::Base
  def self.definition
    {
      name: "stagnant_stock",
      description: "滞留在庫（最終出荷から長く出荷されていない商品）の一覧（滞留日数の長い順）",
      parameters: {
        type: "OBJECT",
        properties: {
          threshold_days: {
            type: "INTEGER",
            description: "滞留とみなす日数（#{Reports::StagnantStockReport::THRESHOLD_DAYS_OPTIONS.join(' / ')} 日、" \
                         "既定#{Reports::StagnantStockReport::DEFAULT_THRESHOLD_DAYS}日）"
          }
        }
      }
    }
  end

  def call
    report = Reports::StagnantStockReport.new(threshold_days: args["threshold_days"])
    rows = report.rows
    {
      threshold_days: report.threshold_days,
      stagnant_count: rows.size,
      products: rows.first(LIMIT).map do |row|
        {
          code: row.product_variant.sku, name: row.product_variant.product_name,
          total_quantity: row.total_quantity,
          allocatable_quantity: row.allocatable_quantity,
          last_shipped_on: row.last_shipped_on&.iso8601,
          stagnant_days: row.stagnant_days
        }
      end
    }
  end
end
