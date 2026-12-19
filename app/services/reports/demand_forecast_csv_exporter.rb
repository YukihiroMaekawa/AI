# frozen_string_literal: true

# 需要予測の結果をSKUごとに出力するCSV。
class Reports::DemandForecastCsvExporter < BaseCsvExporter
  HEADERS = %w[
    sku product_name color size period_days history_from history_to current_stock
    allocatable_stock sales_quantity daily_average forecast_demand shortage order_quantity
    daily_history weekly_history
  ].freeze

  def initialize(rows, period_days:, history_from:, history_to:)
    super(rows)
    @period_days = period_days
    @history_from = history_from
    @history_to = history_to
  end

  private

  def rows_for(row)
    variant = row.product_variant
    [ [
      variant.sku, variant.product_name, variant.color, variant.size,
      @period_days, @history_from.iso8601, @history_to.iso8601,
      row.current_stock, row.allocatable_stock,
      row.has_history? ? row.sales_quantity : "実績なし",
      row.daily_average, row.forecast_demand, row.shortage_label,
      row.has_history? ? row.order_quantity : "実績なし",
      row.daily_history.map { |day| "#{day.date.iso8601}:#{day.quantity}" }.join(";"),
      row.weekly_history.map { |week| "#{week.label}:#{week.quantity}" }.join(";")
    ] ]
  end
end
