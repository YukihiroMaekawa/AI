# frozen_string_literal: true

# ポイント負債・利用状況レポート画面。現在の未使用残高と期限別残高、
# 指定期間の台帳増減、顧客ランク分布を表示する。
# 集計と条件の正規化は Reports::PointReport が担い、画面は表示に徹する。
# props の項目はレポート側の Struct 定義が正で、ここでは再列挙しない
# （期限間近の日数だけは PointLot の定数を足す）。
class PointReportsController < ApplicationController
  def index
    report = build_report
    # 増減行だけページングする（合計・期限別・ランク分布とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.movement_rows)
    render inertia: "point_reports/index", props: {
      from: report.from.iso8601,
      to: report.to.iso8601,
      granularity: report.granularity,
      granularity_options: Reports::PointReport.granularity_options,
      summary: report.summary.to_h.merge(expiring_soon_days: PointLot::EXPIRING_SOON_DAYS),
      movement_rows: page_rows.map(&:to_h),
      pagination: pagination,
      movement_total: report.movement_total.to_h,
      expiry_rows: report.expiry_rows.map(&:to_h),
      rank_rows: report.rank_rows.map(&:to_h)
    }
  end

  def export
    report = build_report
    send_data Reports::PointCsvExporter.new(report).call,
              filename: "points_#{report.from.strftime('%Y%m%d')}_#{report.to.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::PointReport.new(from: params[:from], to: params[:to],
                             granularity: params[:granularity])
  end
end
