# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Responder do
  def create_conversation(question: "在庫が少ない商品は？")
    conversation = AiConversation.create!(title: question, user: ai_admin)
    conversation.ai_messages.create!(role: "user", body: question)
    conversation
  end

  def text_response(text)
    { "candidates" => [ { "content" => { "role" => "model", "parts" => [ { "text" => text } ] } } ] }
  end

  def function_call_response(name, args)
    {
      "candidates" => [ {
        "content" => {
          "role" => "model",
          "parts" => [ { "functionCall" => { "name" => name, "args" => args } } ]
        }
      } ]
    }
  end

  it "executes tool calls and returns the final answer with tool names" do
    create_stocked_product(code: "AI-101", quantity: 1, low_stock_threshold: 5)
    client = instance_double(AiAssistant::GeminiClient)
    calls = []
    responses = [ function_call_response("low_stock_alerts", {}),
                  text_response("AI-101 が不足しています") ]
    allow(client).to receive(:generate_content) do |kwargs|
      calls << kwargs[:contents]
      responses.shift
    end

    result = described_class.new(user: ai_admin, client: client).call(create_conversation)

    expect(result[:body]).to eq("AI-101 が不足しています")
    expect(result[:tool_names]).to eq([ "low_stock_alerts" ])
    # 2回目の呼び出しにはツール結果（実データ）が渡っている
    expect(calls.size).to eq(2)
    tool_result = calls.last.last[:parts].first[:functionResponse][:response]
    expect(tool_result[:alerts].map { |alert| alert[:code] }).to include("AI-101")
  end

  it "passes conversation history in order" do
    conversation = create_conversation(question: "最初の質問")
    conversation.ai_messages.create!(role: "assistant", body: "最初の回答")
    conversation.ai_messages.create!(role: "user", body: "続きの質問")
    client = instance_double(AiAssistant::GeminiClient)
    allow(client).to receive(:generate_content).and_return(text_response("続きの回答"))

    described_class.new(user: ai_admin, client: client).call(conversation)

    expect(client).to have_received(:generate_content) do |kwargs|
      expect(kwargs[:contents].map { |content| content[:role] }).to eq(%w[user model user])
      expect(kwargs[:contents].last[:parts].first[:text]).to eq("続きの質問")
    end
  end

  it "raises when the model keeps calling tools beyond the round limit" do
    client = instance_double(AiAssistant::GeminiClient)
    allow(client).to receive(:generate_content)
      .and_return(function_call_response("dashboard_summary", {}))

    expect {
      described_class.new(user: ai_admin, client: client).call(create_conversation)
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error|
      expect(error.kind).to eq(:too_many_tool_calls)
    }
  end

  it "raises when the response has no text" do
    client = instance_double(AiAssistant::GeminiClient)
    allow(client).to receive(:generate_content).and_return({ "candidates" => [] })

    expect {
      described_class.new(user: ai_admin, client: client).call(create_conversation)
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error|
      expect(error.kind).to eq(:empty_response)
    }
  end
end
