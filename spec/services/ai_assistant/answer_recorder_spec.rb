# frozen_string_literal: true

require "rails_helper"

# 質問・回答・操作提案の保存（生成は Responder へ委譲し、ダブルで止める）
RSpec.describe AiAssistant::AnswerRecorder do
  let(:conversation) { AiConversation.create!(title: "質問", user: ai_admin) }
  let(:responder) { instance_double(AiAssistant::Responder) }

  it "saves the question first, then the answer and proposals" do
    allow(responder).to receive(:call).with(conversation).and_return(
      body: "回答です", tool_names: [ "search_stock" ], attachments: { "charts" => [] },
      proposals: [ { kind: "allocate_order", order_number: "ORD-1", warehouse_code: "MAIN",
                     summary: "引当します" } ]
    )

    described_class.call(conversation, "在庫は？", responder: responder)

    messages = conversation.ai_messages.order(:id)
    expect(messages.map { |message| [ message.role, message.body ] })
      .to eq([ [ "user", "在庫は？" ], [ "assistant", "回答です" ] ])
    expect(messages.last.tool_names).to eq([ "search_stock" ])
    expect(messages.last.ai_operation_proposals.sole.summary).to eq("引当します")
  end

  it "keeps the question and records the failure reason when generation fails" do
    allow(responder).to receive(:call)
      .and_raise(AiAssistant::GeminiClient::Error.new(:rate_limited, "利用上限に達しました"))

    described_class.call(conversation, "在庫は？", responder: responder)

    messages = conversation.ai_messages.order(:id)
    expect(messages.map(&:role)).to eq(%w[user assistant])
    expect(messages.last.error_message).to eq("利用上限に達しました")
  end
end
