# frozen_string_literal: true

# 滞留在庫レポート画面。最終出荷からの日数がしきい値以上の商品を
# 表示する。しきい値は30／60／90日から切り替えられる。
# 集計と滞留の判定は Reports::StagnantStockReport が担い、画面は表示に徹する。
class StagnantStockReportsController < ApplicationController
  def index
    report = build_report
    # 表示だけページングする（集計とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.rows)
    render inertia: "stagnant_stock_reports/index", props: {
      threshold_days: report.threshold_days,
      threshold_options: Reports::StagnantStockReport::THRESHOLD_DAYS_OPTIONS,
      rows: page_rows.map { |row| serialize(row) },
      pagination: pagination
    }
  end

  def export
    report = build_report
    send_data Reports::StagnantStockCsvExporter.new(report.rows, threshold_days: report.threshold_days).call,
              filename: "stagnant_stock_#{Time.zone.today.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::StagnantStockReport.new(threshold_days: params[:threshold_days])
  end

  def serialize(row)
    {
      sku: row.product_variant.sku,
      product_name: row.product_variant.product_name,
      color: row.product_variant.color,
      size: row.product_variant.size,
      total_quantity: row.total_quantity,
      allocatable_quantity: row.allocatable_quantity,
      last_shipped_on: row.last_shipped_on&.iso8601,
      stagnant_days: row.stagnant_days
    }
  end
end
