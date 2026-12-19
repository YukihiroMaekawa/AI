# frozen_string_literal: true

# 問い合わせ分析のCSVエクスポート。
# 画面と同じ集計を section 列で区切って1ファイルに出す:
# summary（全体）/ category（分類別）/ trend（推移）/
# message（発言数の分布）/ stale（未対応の滞留）。
# 集計条件（期間・粒度）も各行に含め、後から見ても条件が分かるようにする。
class Reports::InquiryCsvExporter < BaseCsvExporter
  HEADERS = %w[
    period_from period_to granularity section key label
    count share_percent completed_count completion_rate_percent
    average_response_hours median_response_hours max_response_hours
    average_message_count order_linked_count order_linked_rate_percent
  ].freeze

  def initialize(report)
    super(entries(report))
    @report = report
  end

  private

  def entries(report)
    [ summary_entry(report.summary) ] +
      report.category_rows.map { |row| category_entry(row) } +
      report.trend_rows.map { |row| trend_entry(row) } +
      report.message_rows.map { |row| bucket_entry("message", row) } +
      report.stale_rows.map { |row| bucket_entry("stale", row) }
  end

  def summary_entry(summary)
    {
      section: "summary", key: "total", label: "全体",
      count: summary.total_count, completed_count: summary.completed_count,
      completion_rate_percent: summary.completion_rate_percent,
      average_response_hours: summary.average_response_hours,
      median_response_hours: summary.median_response_hours,
      max_response_hours: summary.max_response_hours,
      average_message_count: summary.average_message_count,
      order_linked_count: summary.order_linked_count,
      order_linked_rate_percent: summary.order_linked_rate_percent
    }
  end

  def category_entry(row)
    {
      section: "category", key: row.key, label: row.label,
      count: row.count, share_percent: row.share_percent,
      completed_count: row.completed_count,
      completion_rate_percent: row.completion_rate_percent,
      average_response_hours: row.average_response_hours,
      median_response_hours: row.median_response_hours,
      max_response_hours: row.max_response_hours,
      average_message_count: row.average_message_count,
      order_linked_count: row.order_linked_count,
      order_linked_rate_percent: row.order_linked_rate_percent
    }
  end

  def trend_entry(row)
    { section: "trend", key: row.key, label: row.label, count: row.total_count }
  end

  def bucket_entry(section, row)
    { section: section, key: row.key, label: row.label,
      count: row.count, share_percent: row.share_percent }
  end

  def rows_for(entry)
    values = entry.merge(
      period_from: @report.from.iso8601, period_to: @report.to.iso8601,
      granularity: @report.granularity
    )
    [ HEADERS.map { |header| values[header.to_sym] } ]
  end
end
