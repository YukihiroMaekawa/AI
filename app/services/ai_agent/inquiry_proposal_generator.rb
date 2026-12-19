# frozen_string_literal: true

# 問い合わせの分類と返信下書きを生成する。Geminiには対象問い合わせの
# 必要な情報だけを渡し、返された分類はサーバー側で許可値を検証する。
class AiAgent::InquiryProposalGenerator
  SYSTEM_INSTRUCTION = <<~TEXT
    問い合わせを delivery, product, return_exchange, other のいずれかに分類し、
    与えられた事実だけに基づく返信下書きを日本語で作成してください。
    配送日時・返金・補償・原因を推測して約束しないでください。
    JSONオブジェクトのみを返してください。形式は
    {"category":"許可された分類","reply_draft":"返信文"} です。
  TEXT

  def self.call(inquiry:, client: AiAssistant::GeminiClient.new)
    new(inquiry: inquiry, client: client).call
  end

  def initialize(inquiry:, client:)
    @inquiry = inquiry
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
    raise AiAssistant::GeminiClient::Error.new(:invalid_response, "Geminiの応答が不正です") unless
      proposal.is_a?(Hash)

    category = proposal["category"]
    reply_draft = proposal["reply_draft"].to_s.strip
    unless Inquiry::CATEGORIES.key?(category) && reply_draft.present? && reply_draft.length <= 5_000
      raise AiAssistant::GeminiClient::Error.new(
        :invalid_response, "問い合わせの分類または返信下書きが不正です"
      )
    end

    { category: category, reply_draft: reply_draft }
  rescue JSON::ParserError
    raise AiAssistant::GeminiClient::Error.new(:invalid_response, "Geminiの応答を読み取れませんでした")
  end

  private

  def facts
    {
      subject: @inquiry.subject,
      current_category: @inquiry.category,
      messages: @inquiry.inquiry_messages.last(20).map do |message|
        { sender: message.sender_type, body: message.body }
      end
    }
  end
end
