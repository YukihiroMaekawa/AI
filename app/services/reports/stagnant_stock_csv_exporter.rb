# frozen_string_literal: true

# 滞留在庫レポートのCSVエクスポート。
# Reports::StagnantStockReport の行（画面と同じ並び）をそのまま1SKU1行で出す。
# 出荷実績がないSKUの最終出荷日は「実績なし」と出す。
class Reports::StagnantStockCsvExporter < BaseCsvExporter
  HEADERS = %w[
    sku product_name color size threshold_days
    total_quantity allocatable_quantity
    last_shipped_on stagnant_days
  ].freeze

  def initialize(rows, threshold_days:)
    super(rows)
    @threshold_days = threshold_days
  end

  private

  def rows_for(row)
    [ [
      row.product_variant.sku, row.product_variant.product_name,
      row.product_variant.color, row.product_variant.size, @threshold_days,
      row.total_quantity, row.allocatable_quantity,
      row.last_shipped_on&.iso8601 || "実績なし", row.stagnant_days
    ] ]
  end
end
