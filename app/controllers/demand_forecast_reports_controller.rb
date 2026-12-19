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
      rows: page_rows.map { |row| DemandForecastSerializer.row(row) },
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
end
