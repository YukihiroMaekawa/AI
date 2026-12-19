# frozen_string_literal: true

# 返品理由別・商品別の集計画面。集計と期間の正規化は
# Reports::ReturnReasonReport が担い、画面は表示に徹する。
class ReturnReasonReportsController < ApplicationController
  def index
    report = build_report
    product_rows, pagination = paginate_array(report.product_rows)
    render inertia: "return_reason_reports/index", props: {
      from: report.from.iso8601,
      to: report.to.iso8601,
      summary: report.summary.to_h,
      reason_rows: report.reason_rows.map(&:to_h),
      product_rows: product_rows.map(&:to_h),
      pagination: pagination
    }
  end

  def export
    report = build_report
    send_data Reports::ReturnReasonCsvExporter.new(report).call,
              filename: "return_reasons_#{report.from.strftime('%Y%m%d')}_" \
                        "#{report.to.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::ReturnReasonReport.new(from: params[:from], to: params[:to])
  end
end
