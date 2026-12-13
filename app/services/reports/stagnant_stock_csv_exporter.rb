# frozen_string_literal: true

# 滞留在庫レポートのCSVエクスポート。
# Reports::StagnantStockReport の行（画面と同じ並び）をそのまま1商品1行で出す。
# 出荷実績がない商品の最終出荷日は「実績なし」と出す。
class Reports::StagnantStockCsvExporter < BaseCsvExporter
  HEADERS = %w[
    product_code product_name threshold_days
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
      row.product.code, row.product.name, @threshold_days,
      row.total_quantity, row.allocatable_quantity,
      row.last_shipped_on&.iso8601 || "実績なし", row.stagnant_days
    ] ]
  end
end
