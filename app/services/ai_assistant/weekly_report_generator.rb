# frozen_string_literal: true

# AI定期レポートの生成。前週（月曜〜日曜）の集計を
# AiAssistant::WeeklyReportMetrics で確定させ、Gemini には
# その数値の文章化だけを任せて AiWeeklyReport に保存する。
# 同じ対象期間のレポートが既にあれば再生成せず既存を返す
# （週次cronの再実行・手動生成の重複で二重に作らない）。
# APIキー未設定時は GeminiClient のエラーで止まる（fail-closed）。
class AiAssistant::WeeklyReportGenerator
  SYSTEM_INSTRUCTION = <<~TEXT
    あなたは注文管理システムの週次レポートを作成する担当者です。
    入力JSONの集計値だけを根拠に、日本語で簡潔なレポートを書いてください。
    JSONに無い数字・原因・見通しを推測で書かないでください。
    構成は「概要」「売上」「在庫」「問い合わせ」「次週の注目点」とし、
    各見出しの下に箇条書きで根拠となる数字を含めてください。
    前週比が null の場合は割合に触れず、金額や件数の差だけを述べてください。
    在庫は生成時点の現在庫、問い合わせの現在件数は生成時点の状態です。
    その前提が分かるように書いてください。
  TEXT

  # 対象期間（前週の月曜〜日曜）。画面の対象表示と生成で共用する正
  def self.target_period(reference_date: Time.zone.today)
    period_start = reference_date.beginning_of_week - 7.days
    [ period_start, period_start + 6.days ]
  end

  def self.call(reference_date: Time.zone.today,
                client: AiAssistant::GeminiClient.new,
                metrics_builder: AiAssistant::WeeklyReportMetrics)
    new(reference_date: reference_date, client: client,
        metrics_builder: metrics_builder).call
  end

  def initialize(reference_date:, client:, metrics_builder:)
    @reference_date = reference_date
    @client = client
    @metrics_builder = metrics_builder
  end

  def call
    period_start, period_end = self.class.target_period(reference_date: @reference_date)
    existing = AiWeeklyReport.find_by(period_start: period_start, period_end: period_end)
    return existing if existing

    generated_at = Time.current
    metrics = @metrics_builder.call(period_start: period_start, period_end: period_end,
                                    generated_at: generated_at)
    summary = generate_summary(metrics)
    AiWeeklyReport.create!(
      period_start: period_start,
      period_end: period_end,
      summary: summary,
      metrics: metrics,
      model: @client.model,
      generated_at: generated_at
    )
  rescue ActiveRecord::RecordNotUnique
    # 同時生成で先に保存されたレポートを返す
    AiWeeklyReport.find_by!(period_start: period_start, period_end: period_end)
  end

  private

  def generate_summary(metrics)
    response = @client.generate_content(
      contents: [ { role: "user", parts: [ { text: prompt(metrics) } ] } ],
      system_instruction: SYSTEM_INSTRUCTION,
      tools: []
    )
    summary = response.dig("candidates", 0, "content", "parts")
                      &.filter_map { |part| part["text"] }
                      &.join("\n")
                      &.strip
    return summary if summary.present?

    raise AiAssistant::GeminiClient::Error.new(
      :empty_response, "Gemini からレポート本文が返りませんでした。時間をおいて再度お試しください"
    )
  end

  def prompt(metrics)
    <<~TEXT
      次の週次集計JSONをもとに、AI定期レポートを作成してください。

      #{JSON.pretty_generate(metrics)}
    TEXT
  end
end
