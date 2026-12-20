# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAgent::DeliveryNoticeGenerator do
  it "sends only overdue facts to Gemini and returns the generated notification" do
    order = orders(:ord_001)
    client = instance_double(AiAssistant::GeminiClient)
    expect(client).to receive(:generate_content) do |contents:, system_instruction:, tools:|
      expect(JSON.parse(contents.first.dig(:parts, 0, :text))).to eq(
        "delivery_date" => order.delivery_date.iso8601,
        "days_overdue" => 3
      )
      expect(system_instruction).to include("到着予定日")
      expect(tools).to eq([])
      {
        "candidates" => [
          { "content" => { "parts" => [ { "text" => '{"notification":"配送遅延をお詫びいたします。"}' } ] } }
        ]
      }
    end

    expect(described_class.call(order: order, today: order.delivery_date + 3.days, client: client))
      .to eq("配送遅延をお詫びいたします。")
  end

  it "rejects an empty generated notification" do
    client = instance_double(
      AiAssistant::GeminiClient,
      generate_content: {
        "candidates" => [
          { "content" => { "parts" => [ { "text" => { notification: " " }.to_json } ] } }
        ]
      }
    )

    expect {
      described_class.call(order: orders(:ord_001), client: client)
    }.to raise_error(AiAssistant::GeminiClient::Error, "配送遅延通知の本文が不正です")
  end

  it "rejects an oversized generated notification" do
    client = instance_double(
      AiAssistant::GeminiClient,
      generate_content: {
        "candidates" => [
          { "content" => { "parts" => [ { "text" => { notification: "文" * 5_001 }.to_json } ] } }
        ]
      }
    )

    expect {
      described_class.call(order: orders(:ord_001), client: client)
    }.to raise_error(AiAssistant::GeminiClient::Error, "配送遅延通知の本文が不正です")
  end

  it "rejects malformed JSON returned by Gemini" do
    client = instance_double(
      AiAssistant::GeminiClient,
      generate_content: {
        "candidates" => [
          { "content" => { "parts" => [ { "text" => "not JSON" } ] } }
        ]
      }
    )

    expect {
      described_class.call(order: orders(:ord_001), client: client)
    }.to raise_error(
      AiAssistant::GeminiClient::Error, "配送遅延通知の応答を読み取れませんでした"
    )
  end
end
