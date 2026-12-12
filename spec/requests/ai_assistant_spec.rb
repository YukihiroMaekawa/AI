# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI assistant" do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  def stub_answer(body: "回答です", tool_names: [ "search_stock" ])
    allow(GeminiClient).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "role" => "model",
                                           "parts" => [ { "text" => body } ] } } ] }
    )
  end

  it "index is disabled without an API key" do
    ENV.delete("GEMINI_API_KEY")

    get ai_assistant_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("ai_assistant/index")
    expect(inertia_props.fetch("enabled")).to be(false)
  end

  it "create does not accept questions without an API key" do
    ENV.delete("GEMINI_API_KEY")

    expect {
      post ai_assistant_conversations_path, params: { question: "在庫は？" }
    }.not_to change(AiConversation, :count)
    expect(response).to redirect_to(ai_assistant_path)
  end

  it "create saves the question and the answer as history" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_answer

    post ai_assistant_conversations_path, params: { question: "在庫が少ない商品は？" }

    conversation = AiConversation.last
    expect(response).to redirect_to(ai_assistant_path(conversation_id: conversation.id))
    expect(conversation.title).to eq("在庫が少ない商品は？")
    expect(conversation.ai_messages.map { |message| [ message.role, message.body ] })
      .to eq([ [ "user", "在庫が少ない商品は？" ], [ "assistant", "回答です" ] ])
  end

  it "ask appends to an existing conversation" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_answer(body: "続きの回答")
    conversation = AiConversation.create!(title: "最初の質問")
    conversation.ai_messages.create!(role: "user", body: "最初の質問")
    conversation.ai_messages.create!(role: "assistant", body: "最初の回答")

    post ask_ai_assistant_conversation_path(conversation), params: { question: "続き" }

    expect(conversation.ai_messages.count).to eq(4)
    expect(conversation.ai_messages.last.body).to eq("続きの回答")
  end

  it "keeps the question and records the failure reason when Gemini errors" do
    ENV["GEMINI_API_KEY"] = "test-key"
    allow(GeminiClient).to receive(:generate_content)
      .and_raise(GeminiClient::Error.new(:rate_limited, "利用上限に達しました"))

    post ai_assistant_conversations_path, params: { question: "在庫は？" }

    messages = AiConversation.last.ai_messages
    expect(messages.map(&:role)).to eq(%w[user assistant])
    expect(messages.last.error_message).to eq("利用上限に達しました")
  end

  it "index shows history and the selected conversation" do
    ENV["GEMINI_API_KEY"] = "test-key"
    old = AiConversation.create!(title: "古い会話", updated_at: 1.day.ago)
    old.ai_messages.create!(role: "user", body: "古い質問")
    AiConversation.create!(title: "新しい会話")

    get ai_assistant_path, params: { conversation_id: old.id }

    expect(inertia_props.fetch("enabled")).to be(true)
    expect(inertia_prop_values("conversations", "title")).to eq([ "新しい会話", "古い会話" ])
    expect(inertia_props.fetch("conversation").fetch("id")).to eq(old.id)
    expect(inertia_prop_values("messages", "body")).to eq([ "古い質問" ])
  end

  it "destroy deletes the conversation with its messages" do
    conversation = AiConversation.create!(title: "消す会話")
    conversation.ai_messages.create!(role: "user", body: "質問")

    expect {
      delete ai_assistant_conversation_path(conversation)
    }.to change(AiConversation, :count).by(-1).and change(AiMessage, :count).by(-1)
  end

  it "records audit logs for viewing and asking without message bodies" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_answer

    get ai_assistant_path
    post ai_assistant_conversations_path, params: { question: "秘密の質問文" }

    logs = AuditLog.where(feature: "ai_assistant")
    expect(logs.map(&:action)).to include("index", "created")
    expect(logs.map { |log| log.field_changes.to_s }).not_to include("秘密の質問文")
  end
end
