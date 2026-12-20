# frozen_string_literal: true

# 問い合わせ分析画面。指定期間の分類別件数と推移、対応時間、
# 注文との関係、発言数の分布と、現在の未対応の滞留を表示する。
# 集計と条件の正規化は Reports::InquiryReport が担い、画面は表示に徹する。
class InquiryReportsController < ApplicationController
  def index
    report = build_report
    # 推移だけページングする（分類別・分布・滞留とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.trend_rows)
    render inertia: "inquiry_reports/index", props: {
      from: report.from.iso8601,
      to: report.to.iso8601,
      granularity: report.granularity,
      granularity_options: Reports::InquiryReport.granularity_options,
      categories: Inquiry.category_options,
      summary: report.summary.to_h,
      category_rows: report.category_rows.map(&:to_h),
      trend_rows: page_rows.map(&:to_h),
      pagination: pagination,
      message_rows: report.message_rows.map(&:to_h),
      stale_rows: report.stale_rows.map(&:to_h),
      oldest_rows: report.oldest_rows.map(&:to_h),
      theme_analysis: theme_analysis_props(report)
    }
  end

  def export
    report = build_report
    send_data Reports::InquiryCsvExporter.new(report).call,
              filename: "inquiries_#{report.from.strftime('%Y%m%d')}_" \
                        "#{report.to.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::InquiryReport.new(from: params[:from], to: params[:to],
                               granularity: params[:granularity])
  end

  def theme_analysis_props(report)
    partial_props = request.headers["X-Inertia-Partial-Data"].to_s.split(",")
    return if partial_props.any? && !partial_props.include?("theme_analysis")

    result = Reports::InquiryThemeAnalysis.call(report:)
    {
      enabled: result.enabled,
      failed: false,
      analyzed_count: result.analyzed_count,
      themes: result.themes.map(&:to_h),
      trend_rows: result.trend_rows.map(&:to_h),
      suggestions: result.suggestions
    }
  rescue AiAssistant::GeminiClient::Error
    {
      enabled: true,
      failed: true,
      analyzed_count: 0,
      themes: [],
      trend_rows: [],
      suggestions: []
    }
  end
end
