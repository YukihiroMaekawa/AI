# frozen_string_literal: true

# 在庫日数レポート画面。商品ごとに在庫日数（引当可能数 ÷ 1日あたり
# 出荷量）を表示する。算出期間は30／90／180日から切り替えられる。
# 集計と警告区分の判定は Reports::StockDaysReport が担い、画面は表示に徹する。
class StockDaysReportsController < ApplicationController
  def index
    report = build_report
    render inertia: "stock_days_reports/index", props: {
      period_days: report.period_days,
      period_options: Reports::StockDaysReport::PERIOD_DAYS_OPTIONS,
      rows: report.rows.map { |row| serialize(row) }
    }
  end

  def export
    report = build_report
    send_data Reports::StockDaysCsvExporter.new(report.rows, period_days: report.period_days).call,
              filename: "stock_days_#{Time.zone.today.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::StockDaysReport.new(period_days: params[:period_days])
  end

  def serialize(row)
    {
      product_code: row.product.code,
      product_name: row.product.name,
      total_quantity: row.total_quantity,
      allocatable_quantity: row.allocatable_quantity,
      shipped_quantity: row.shipped_quantity,
      returned_quantity: row.returned_quantity,
      net_shipped_quantity: row.net_shipped_quantity,
      daily_shipment_quantity: row.daily_shipment_quantity,
      stock_days: row.stock_days,
      warning_level: row.warning_level,
      warning_label: row.warning_label
    }
  end
end
