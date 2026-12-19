# frozen_string_literal: true

# AI定期レポート画面の表示整形。一覧用の要約と、選択中レポートの
# 本文・主要指標カードを組み立てる。指標のラベルと単位はサーバーが
# 決め、フロントは表示だけを行う。
class AiWeeklyReportSerializer
  def initialize(report)
    @report = report
  end

  def base
    {
      id: @report.id,
      period_label: @report.period_label,
      generated_at: @report.generated_at.iso8601,
      model: @report.model
    }
  end

  def detail
    base.merge(
      summary: @report.summary,
      metric_cards: metric_cards
    )
  end

  private

  def metric_cards
    metrics = @report.metrics || {}
    sales = metrics["sales"] || {}
    inventory = metrics["inventory"] || {}
    inquiries = metrics["inquiries"] || {}

    [
      card("売上（税込）", sales["amount_including_tax"], "円"),
      card("前週比", sales["amount_change_percent"], "%"),
      card("現在庫", inventory["total_quantity"], "個"),
      card("低在庫SKU", inventory["low_stock_count"], "件"),
      card("問い合わせ受付", inquiries["received_count"], "件"),
      card("問い合わせ完了", inquiries["completed_count"], "件")
    ].compact
  end

  def card(label, value, unit)
    return nil if value.nil?

    { label: label, value: value, unit: unit }
  end
end
