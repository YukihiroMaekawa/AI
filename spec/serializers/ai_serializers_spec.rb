# frozen_string_literal: true

require "rails_helper"

# AIアシスタント画面の表示整形（移行前と props の形が変わらないこと）
RSpec.describe "AI serializers" do
  it "AiConversationSerializer keeps the conversation shape" do
    conversation = AiConversation.create!(title: "在庫の質問", user: ai_admin)

    expect(AiConversationSerializer.new(conversation).base).to eq(
      id: conversation.id, title: "在庫の質問",
      updated_at: conversation.updated_at.iso8601
    )
  end

  it "AiMessageSerializer keeps the message and proposal shapes" do
    conversation = AiConversation.create!(title: "質問", user: ai_admin)
    message = conversation.ai_messages.create!(
      role: "assistant", body: "提案します", tool_names: [ "propose_operation" ],
      attachments: { "charts" => [] }
    )
    proposal = message.ai_operation_proposals.create!(
      kind: "allocate_order", order_number: "ORD-1", warehouse_code: "MAIN", summary: "引当します"
    )

    base = AiMessageSerializer.new(message).base
    expect(base[:role]).to eq("assistant")
    expect(base[:tool_names]).to eq([ "propose_operation" ])
    expect(base[:attachments]).to eq({ "charts" => [] })
    expect(base[:proposals]).to eq([ {
      id: proposal.id, kind_label: proposal.kind_label, summary: "引当します",
      status: proposal.status, status_label: proposal.status_label,
      pending: true, result_message: nil
    } ])
  end
end
