# frozen_string_literal: true

# 在庫日数レポートのCSVエクスポート。
# Reports::StockDaysReport の行（画面と同じ並び）をそのまま1商品1行で出す。
class Reports::StockDaysCsvExporter < BaseCsvExporter
  HEADERS = %w[
    product_code product_name period_days
    total_quantity allocatable_quantity
    shipped_quantity returned_quantity net_shipped_quantity
    daily_shipment_quantity stock_days warning_level
  ].freeze

  def initialize(rows, period_days:)
    super(rows)
    @period_days = period_days
  end

  private

  def rows_for(row)
    [ [
      row.product.code, row.product.name, @period_days,
      row.total_quantity, row.allocatable_quantity,
      row.shipped_quantity, row.returned_quantity, row.net_shipped_quantity,
      row.daily_shipment_quantity, row.stock_days, row.warning_label
    ] ]
  end
end
