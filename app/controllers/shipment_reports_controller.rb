# frozen_string_literal: true

# 出荷レポート画面。指定期間の出荷件数と金額を日別・配送業者別に表示する。
# 集計と条件の正規化は Reports::ShipmentReport が担い、画面は表示に徹する。
class ShipmentReportsController < ApplicationController
  def index
    report = build_report
    # 表示だけページングする（合計行とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.rows)
    render inertia: "shipment_reports/index", props: {
      from: report.from.iso8601,
      to: report.to.iso8601,
      rows: page_rows.map(&:to_h),
      pagination: pagination,
      total: report.total.to_h
    }
  end

  def export
    report = build_report
    send_data Reports::ShipmentCsvExporter.new(report).call,
              filename: "shipments_#{report.from.strftime('%Y%m%d')}_#{report.to.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::ShipmentReport.new(from: params[:from], to: params[:to])
  end
end
