# frozen_string_literal: true

# SKUごとの需要予測レポート。需要・不足判定・絞り込みは
# Reports::DemandForecast が担い、画面は表示に徹する。
class DemandForecastReportsController < ApplicationController
  def index
    report = build_report
    page_rows, pagination = paginate_array(report.rows)
    render inertia: "demand_forecast_reports/index", props: {
      period_days: report.period_days,
      period_options: Reports::DemandForecast::PERIOD_OPTIONS,
      shortage_only: report.shortage_only,
      shortage_filter_label: Reports::DemandForecast::SHORTAGE_FILTER_LABEL,
      empty_message: report.empty_message,
      shortage_labels: Reports::DemandForecast::SHORTAGE_LABELS,
      history_from: report.history_from.iso8601,
      history_to: report.history_to.iso8601,
      rows: page_rows.map { |row| serialize(row) },
      pagination: pagination
    }
  end

  def export
    report = build_report
    send_data Reports::DemandForecastCsvExporter.new(
      report.rows, period_days: report.period_days,
      history_from: report.history_from, history_to: report.history_to
    ).call,
              filename: "demand_forecast_#{Time.zone.today.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::DemandForecast.new(period_days: params[:period_days],
                                shortage_only: params[:shortage_only])
  end

  def serialize(row)
    {
      sku: row.product_variant.sku,
      product_name: row.product_variant.product_name,
      color: row.product_variant.color,
      size: row.product_variant.size,
      current_stock: row.current_stock,
      allocatable_stock: row.allocatable_stock,
      sales_quantity: row.has_history? ? row.sales_quantity : nil,
      daily_average: row.daily_average,
      forecast_demand: row.forecast_demand,
      shortage: row.shortage,
      shortage_label: row.shortage_label,
      shortage_color: row.shortage_color,
      order_quantity: row.has_history? ? row.order_quantity : nil,
      has_history: row.has_history?,
      daily_history: row.daily_history.map { |day| { date: day.date.iso8601, quantity: day.quantity } },
      weekly_history: row.weekly_history.map { |week| { label: week.label, quantity: week.quantity } }
    }
  end
end
