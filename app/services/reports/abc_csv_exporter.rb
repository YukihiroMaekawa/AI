# frozen_string_literal: true

# ABC分析のCSVエクスポート。
# Reports::AbcAnalysis の行（画面と同じ並び）をそのまま1商品1行で出す。
class Reports::AbcCsvExporter < BaseCsvExporter
  HEADERS = %w[
    product_code product_name period_days classification
    shipped_quantity returned_quantity net_shipped_quantity
    share_percent cumulative_percent storages suggestion
  ].freeze

  def initialize(rows, period_days:)
    super(rows)
    @period_days = period_days
  end

  private

  def rows_for(row)
    [ [
      row.product.code, row.product.name, @period_days, row.classification,
      row.shipped_quantity, row.returned_quantity, row.net_shipped_quantity,
      row.share_percent, row.cumulative_percent,
      row.storages.map(&:label).join("; "), row.suggestion_label
    ] ]
  end
end
