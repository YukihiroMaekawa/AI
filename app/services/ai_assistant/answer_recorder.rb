# frozen_string_literal: true

# AIアシスタントの質問・回答の保存。質問を先に保存してから回答を生成し、
# 回答（または失敗理由）と操作提案を保存する。生成に失敗しても質問と
# 失敗理由が履歴に残り、会話が壊れないようにする。
class AiAssistant::AnswerRecorder
  def self.call(conversation, question, user: conversation.user, responder: nil)
    responder ||= AiAssistant::Responder.new(user: user)
    new(conversation, question, responder: responder).call
  end

  def initialize(conversation, question, responder:)
    @conversation = conversation
    @question = question
    @responder = responder
  end

  def call
    @conversation.ai_messages.create!(role: "user", body: @question)
    result = @responder.call(@conversation)
    message = @conversation.ai_messages.create!(
      role: "assistant", body: result[:body], tool_names: result[:tool_names],
      attachments: result[:attachments] || {}
    )
    record_proposals(message, result[:proposals])
  rescue AiAssistant::GeminiClient::Error => e
    @conversation.ai_messages.create!(
      role: "assistant",
      body: "回答を生成できませんでした。",
      error_message: e.message
    )
  ensure
    @conversation.touch
  end

  private

  def record_proposals(message, proposals)
    Array(proposals).each do |proposal|
      message.ai_operation_proposals.create!(
        kind: proposal[:kind] || proposal["kind"],
        order_number: proposal[:order_number] || proposal["order_number"],
        warehouse_code: proposal[:warehouse_code] || proposal["warehouse_code"],
        summary: proposal[:summary] || proposal["summary"]
      )
    end
  end
end
