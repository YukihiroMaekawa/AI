# frozen_string_literal: true

require "rails_helper"

# 会話はユーザー所有で、他人の会話・提案には触れないことの検証。
RSpec.describe "AI assistant conversation ownership" do
  let(:other) do
    create_user_with_screens(%w[ai_assistant], email: "ai-other-owner@example.com",
                             role_name: "AI他ユーザー")
  end
  let(:others_conversation) do
    conversation = AiConversation.create!(title: "他人の会話", user: other)
    conversation.ai_messages.create!(role: "user", body: "他人の質問")
    conversation
  end

  it "does not list or open another user's conversation" do
    mine = AiConversation.create!(title: "自分の会話", user: ai_admin)
    others_conversation

    get ai_assistant_path, params: { conversation_id: others_conversation.id }

    expect(inertia_prop_values("conversations", "title")).to eq([ "自分の会話" ])
    expect(inertia_props.fetch("conversation").fetch("id")).to eq(mine.id)
    expect(inertia_prop_values("messages", "body")).not_to include("他人の質問")
  end

  it "does not show ownerless conversations from before the migration" do
    AiConversation.new(title: "所有者なし").save!(validate: false)

    get ai_assistant_path

    expect(inertia_prop_values("conversations", "title")).to eq([])
  end

  it "cannot ask in or delete another user's conversation" do
    post ask_ai_assistant_conversation_path(others_conversation), params: { question: "続き" }
    expect(response).to have_http_status(:not_found)

    delete ai_assistant_conversation_path(others_conversation)
    expect(response).to have_http_status(:not_found)
    expect(AiConversation.exists?(others_conversation.id)).to be(true)
  end

  it "cannot execute or reject another user's proposal" do
    message = others_conversation.ai_messages.create!(role: "assistant", body: "提案します")
    proposal = message.ai_operation_proposals.create!(
      kind: "pack_order", order_number: "ORD-NONE", summary: "箱割り"
    )

    post execute_ai_operation_proposal_path(proposal)
    expect(response).to have_http_status(:not_found)

    post reject_ai_operation_proposal_path(proposal)
    expect(response).to have_http_status(:not_found)
    expect(proposal.reload.status).to eq("pending")
  end

  it "records the owner on a new conversation" do
    ENV["GEMINI_API_KEY"] = "test-key"
    client = instance_double(AiAssistant::GeminiClient, enabled?: true, model: "gemini-test")
    allow(AiAssistant::GeminiClient).to receive(:new).and_return(client)
    allow(client).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "role" => "model",
                                           "parts" => [ { "text" => "回答" } ] } } ] }
    )

    post ai_assistant_conversations_path, params: { question: "在庫は？" }

    expect(AiConversation.last.user).to eq(ai_admin)
  ensure
    ENV.delete("GEMINI_API_KEY")
  end
end
