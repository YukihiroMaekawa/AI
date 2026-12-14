# frozen_string_literal: true

# ABC分析画面。期間内の純出荷量の累計構成比で商品をA/B/Cに分類し、
# ロケーション優先順位に基づく棚配置の移動提案を表示する。
# 集計期間は30／90／180日から切り替えられる（既定90日）。
# 分類と提案の判定は Reports::AbcAnalysis が担い、画面は表示に徹する。
class AbcReportsController < ApplicationController
  def index
    report = build_report
    # 表示だけページングする（分類の集計とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.rows)
    render inertia: "abc_reports/index", props: {
      period_days: report.period_days,
      period_options: Reports::AbcAnalysis::PERIOD_DAYS_OPTIONS,
      a_limit_percent: Reports::AbcAnalysis::A_LIMIT_PERCENT,
      b_limit_percent: Reports::AbcAnalysis::B_LIMIT_PERCENT,
      rows: page_rows.map { |row| AbcAnalysisSerializer.row(row) },
      pagination: pagination
    }
  end

  def export
    report = build_report
    send_data Reports::AbcCsvExporter.new(report.rows, period_days: report.period_days).call,
              filename: "abc_analysis_#{Time.zone.today.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::AbcAnalysis.new(period_days: params[:period_days])
  end
end
