# frozen_string_literal: true

# AI定期レポート画面。週次で自動生成されたレポートの一覧と本文を表示し、
# 追加権限のあるユーザーは前週分を手動でも生成できる。
# 集計と文章化は AiAssistant::WeeklyReportGenerator が担い、
# APIキー未設定時は生成を受け付けない（fail-closed）。
class AiWeeklyReportsController < ApplicationController
  HISTORY_LIMIT = 52

  def index
    reports = AiWeeklyReport.recent.limit(HISTORY_LIMIT).to_a
    report = selected_report(reports)
    period_start, period_end = AiAssistant::WeeklyReportGenerator.target_period
    render inertia: "ai_weekly_reports/index", props: {
      enabled: AiAssistant::GeminiClient.enabled?,
      model: AiAssistant::GeminiClient.model,
      target_period_label: "#{period_start.strftime('%Y/%m/%d')}〜" \
                           "#{period_end.strftime('%Y/%m/%d')}",
      target_generated: reports.any? { |entry| entry.period_start == period_start },
      reports: reports.map { |entry| AiWeeklyReportSerializer.new(entry).base },
      report: report && AiWeeklyReportSerializer.new(report).detail
    }
  end

  def create
    report = AiAssistant::WeeklyReportGenerator.call
    redirect_to ai_weekly_reports_path(report_id: report.id),
                notice: "AI定期レポートを生成しました"
  rescue AiAssistant::GeminiClient::Error => e
    redirect_to ai_weekly_reports_path, alert: e.message
  end

  private

  def selected_report(reports)
    return reports.first if params[:report_id].blank?

    reports.find { |entry| entry.id == params[:report_id].to_i } ||
      AiWeeklyReport.find_by(id: params[:report_id]) ||
      reports.first
  end
end
