# frozen_string_literal: true

# 配送遅延通知の本文だけを生成する。注文番号や顧客情報は Gemini に渡さず、
# 事実にない遅延理由・到着予定・補償を含めないよう制約する。
class AiAgent::DeliveryNoticeGenerator
  SYSTEM_INSTRUCTION = <<~TEXT
    配送遅延をお詫びし、配送状況を確認中であることと、進捗が分かり次第
    改めて案内することを伝える日本語の通知本文を作成してください。
    与えられた事実だけを使い、遅延原因・到着予定日・追跡状況・補償を
    推測または約束しないでください。注文番号や個人情報は含めないでください。
    JSONオブジェクトのみを返してください。形式は {"notification":"通知本文"} です。
  TEXT

  def self.call(order:, today: Date.current, client: AiAssistant::GeminiClient.new)
    new(order:, today:, client:).call
  end

  def initialize(order:, today:, client:)
    @order = order
    @today = today
    @client = client
  end

  def call
    response = @client.generate_content(
      contents: [ { role: "user", parts: [ { text: JSON.generate(facts) } ] } ],
      system_instruction: SYSTEM_INSTRUCTION,
      tools: []
    )
    text = response.dig("candidates", 0, "content", "parts")
                   &.filter_map { |part| part["text"] }&.join
    proposal = JSON.parse(text.to_s)
    notification = proposal["notification"].to_s.strip if proposal.is_a?(Hash)
    unless notification.present? && notification.length <= 5_000
      raise AiAssistant::GeminiClient::Error.new(
        :invalid_response, "配送遅延通知の本文が不正です"
      )
    end

    notification
  rescue JSON::ParserError
    raise AiAssistant::GeminiClient::Error.new(
      :invalid_response, "配送遅延通知の応答を読み取れませんでした"
    )
  end

  private

  def facts
    {
      delivery_date: @order.delivery_date.iso8601,
      days_overdue: @order.days_overdue(@today)
    }
  end
end
