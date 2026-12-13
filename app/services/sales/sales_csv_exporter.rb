# frozen_string_literal: true

# 売上集計のCSVエクスポート。Sales::SalesReport の集計行（画面と同じ並び）と
# 合計行を出す。集計条件（期間・軸・粒度）も各行に含め、後から見ても
# どの条件の集計か分かるようにする。
class Sales::SalesCsvExporter < BaseCsvExporter
  HEADERS = %w[
    period_from period_to group_by granularity
    key label sub_label quantity
    sale_amount_including_tax return_amount_including_tax
    amount_excluding_tax tax_amount amount_including_tax
  ].freeze

  def initialize(report)
    super(report.rows + [ report.total ])
    @report = report
  end

  private

  def rows_for(row)
    [ [
      @report.from.iso8601, @report.to.iso8601,
      @report.group_by, @report.granularity,
      row.key, row.label, row.sub_label, row.quantity,
      row.sale_amount_including_tax, row.return_amount_including_tax,
      row.amount_excluding_tax, row.tax_amount, row.amount_including_tax
    ] ]
  end
end
