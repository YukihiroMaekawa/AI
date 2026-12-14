# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI assistant" do
  # レート制限のカウントはフェイクRedisで隔離する（実Redisの状態に依存しない）
  let(:rate_limit_redis) { FakeRedis.new }

  before do
    allow(ApiRateLimiter).to receive(:redis).and_return(rate_limit_redis)
  end

  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  # AiAssistant::GeminiClient の生成を差し替え、インスタンスをダブルにする
  def stub_gemini_client
    client = instance_double(AiAssistant::GeminiClient, enabled?: true, model: "gemini-test")
    allow(AiAssistant::GeminiClient).to receive(:new).and_return(client)
    client
  end

  def stub_answer(body: "回答です", tool_names: [ "search_stock" ])
    allow(stub_gemini_client).to receive(:generate_content).and_return(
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
    conversation = AiConversation.create!(title: "最初の質問", user: ai_admin)
    conversation.ai_messages.create!(role: "user", body: "最初の質問")
    conversation.ai_messages.create!(role: "assistant", body: "最初の回答")

    post ask_ai_assistant_conversation_path(conversation), params: { question: "続き" }

    expect(conversation.ai_messages.count).to eq(4)
    expect(conversation.ai_messages.last.body).to eq("続きの回答")
  end

  it "keeps the question and records the failure reason when Gemini errors" do
    ENV["GEMINI_API_KEY"] = "test-key"
    allow(stub_gemini_client).to receive(:generate_content)
      .and_raise(AiAssistant::GeminiClient::Error.new(:rate_limited, "利用上限に達しました"))

    post ai_assistant_conversations_path, params: { question: "在庫は？" }

    messages = AiConversation.last.ai_messages
    expect(messages.map(&:role)).to eq(%w[user assistant])
    expect(messages.last.error_message).to eq("利用上限に達しました")
  end

  it "rejects questions over the per-minute limit without saving them" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_answer
    conversation = AiConversation.create!(title: "最初の質問", user: ai_admin)

    # 仕様: 送信はユーザーごとに毎分10回まで
    10.times do
      post ask_ai_assistant_conversation_path(conversation), params: { question: "質問" }
    end
    expect {
      post ask_ai_assistant_conversation_path(conversation), params: { question: "11回目" }
    }.not_to change(AiMessage, :count)
    expect(response).to redirect_to(ai_assistant_path(conversation_id: conversation.id))
    follow_redirect!
    expect(inertia_props.dig("errors", "question"))
      .to eq("質問の送信が多すぎます。60秒ほど待ってから再度お試しください")
  end

  it "rejects a new conversation over the per-minute limit without creating it" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_answer

    10.times do
      post ai_assistant_conversations_path, params: { question: "質問" }
    end
    expect {
      post ai_assistant_conversations_path, params: { question: "11回目" }
    }.not_to change(AiConversation, :count)
    expect(response).to redirect_to(ai_assistant_path)
  end

  it "counts the rate limit per user" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_answer

    10.times do
      post ai_assistant_conversations_path, params: { question: "質問" }
    end
    # 同じIPでも別ユーザーなら数え直しになる
    sign_in_as(create_user_with_screens(%w[ai_assistant], email: "ai-other@example.com",
                                        role_name: "AI別ユーザー"))
    post ai_assistant_conversations_path, params: { question: "別ユーザーから" }

    expect(AiConversation.last.title).to eq("別ユーザーから")
  end

  it "index shows history and the selected conversation" do
    ENV["GEMINI_API_KEY"] = "test-key"
    old = AiConversation.create!(title: "古い会話", updated_at: 1.day.ago, user: ai_admin)
    old.ai_messages.create!(role: "user", body: "古い質問")
    AiConversation.create!(title: "新しい会話", user: ai_admin)

    get ai_assistant_path, params: { conversation_id: old.id }

    expect(inertia_props.fetch("enabled")).to be(true)
    expect(inertia_prop_values("conversations", "title")).to eq([ "新しい会話", "古い会話" ])
    expect(inertia_props.fetch("conversation").fetch("id")).to eq(old.id)
    expect(inertia_prop_values("messages", "body")).to eq([ "古い質問" ])
  end

  it "destroy deletes the conversation with its messages" do
    conversation = AiConversation.create!(title: "消す会話", user: ai_admin)
    conversation.ai_messages.create!(role: "user", body: "質問")

    expect {
      delete ai_assistant_conversation_path(conversation)
    }.to change(AiConversation, :count).by(-1).and change(AiMessage, :count).by(-1)
  end

  it "destroy sends the result message as flash for the layout to show" do
    conversation = AiConversation.create!(title: "消す会話", user: ai_admin)

    delete ai_assistant_conversation_path(conversation)
    follow_redirect!

    expect(inertia_flash).to eq("notice" => "会話を削除しました")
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
  it "index includes proactive alerts and question suggestions" do
    ENV.delete("GEMINI_API_KEY")
    product = create_stocked_product(code: "AI-REQ1", quantity: 0,
                                     low_stock_threshold: 3)[:product]
    create_order_with_line(order_number: "ORD-AI-REQ1", product: product, quantity: 1,
                           delivery_date: Time.zone.today - 1)

    get ai_assistant_path

    expect(inertia_props.fetch("suggestions")).to include("返品の手順を教えて")
    titles = inertia_props.fetch("alerts").map { |alert| alert.fetch("title") }.join
    expect(titles).to include("配送予定日を過ぎた注文")
  end

  it "execute_operation runs a confirmed proposal and records an audit log" do
    stocked = create_stocked_product(code: "AI-REQ2", quantity: 5)
    create_order_with_line(order_number: "ORD-AI-REQ2", product: stocked[:product], quantity: 1)
    message = AiConversation.create!(title: "t", user: ai_admin).ai_messages
                            .create!(role: "assistant", body: "提案します")
    proposal = message.ai_operation_proposals.create!(
      kind: "allocate_order", order_number: "ORD-AI-REQ2",
      warehouse_code: stocked[:warehouse].code, summary: "引当"
    )

    post execute_ai_operation_proposal_path(proposal)

    expect(response).to redirect_to(
      ai_assistant_path(conversation_id: message.ai_conversation_id)
    )
    expect(proposal.reload.status).to eq("executed")
    expect(Order.find_by(order_number: "ORD-AI-REQ2").status).to eq("allocated")
    expect(AuditLog.where(feature: "ai_assistant", action: "execute_operation")).to exist
  end

  it "reject_operation marks the proposal rejected without executing" do
    message = AiConversation.create!(title: "t", user: ai_admin).ai_messages
                            .create!(role: "assistant", body: "提案します")
    proposal = message.ai_operation_proposals.create!(
      kind: "pack_order", order_number: "ORD-NONE", summary: "箱割り"
    )

    post reject_ai_operation_proposal_path(proposal)

    expect(proposal.reload.status).to eq("rejected")

    # 処理済みの提案を却下しても状態は変わらない
    post reject_ai_operation_proposal_path(proposal)
    expect(proposal.reload.status).to eq("rejected")
  end

  it "execute_operation reports failure when the state changed" do
    message = AiConversation.create!(title: "t", user: ai_admin).ai_messages
                            .create!(role: "assistant", body: "提案します")
    proposal = message.ai_operation_proposals.create!(
      kind: "pack_order", order_number: "ORD-MISSING", summary: "箱割り"
    )

    post execute_ai_operation_proposal_path(proposal)

    expect(proposal.reload.status).to eq("failed")
  end
end
