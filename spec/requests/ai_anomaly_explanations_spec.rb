# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI anomaly explanations" do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  def create_payment_failures(count)
    count.times do
      order = create_order_with_line(
        order_number: "ORD-#{SecureRandom.hex(4)}",
        product: create_product(code: "P#{SecureRandom.hex(3)}"),
        quantity: 1
      )
      order.card_payment_histories.create!(
        kind: "charge", status: "failed", amount: 1_000,
        message: "カードが拒否されました"
      )
    end
  end

  def stub_gemini
    client = instance_double(AiAssistant::GeminiClient, enabled?: true,
                                                       model: "gemini-test")
    allow(AiAssistant::GeminiClient).to receive(:new).and_return(client)
    allow(client).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "parts" => [ { "text" => "原因候補です" } ] } } ] }
    )
    client
  end

  it "shows detected anomalies on the AI assistant page" do
    ENV.delete("GEMINI_API_KEY")
    create_payment_failures(3)

    get ai_assistant_path

    anomalies = inertia_props.fetch("anomalies")
    anomaly = anomalies.find { |entry| entry["kind"] == "payment_failures" }
    expect(anomaly).to include("recent_count" => 3, "previous_count" => 0,
                               "explanation" => nil, "can_explain" => false)
  end

  it "generates and saves an explanation" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_gemini
    create_payment_failures(3)

    expect {
      post explain_ai_anomaly_path(kind: "payment_failures")
    }.to change(AiAnomalyExplanation, :count).by(1)

    expect(response).to redirect_to(ai_assistant_path)
    expect(AiAnomalyExplanation.last.explanation).to eq("原因候補です")
  end

  it "does not generate without an API key" do
    ENV.delete("GEMINI_API_KEY")
    create_payment_failures(3)

    expect {
      post explain_ai_anomaly_path(kind: "payment_failures")
    }.not_to change(AiAnomalyExplanation, :count)
    expect(response).to redirect_to(ai_assistant_path)
  end

  it "does not generate for an undetected kind" do
    ENV["GEMINI_API_KEY"] = "test-key"
    stub_gemini

    expect {
      post explain_ai_anomaly_path(kind: "payment_failures")
    }.not_to change(AiAnomalyExplanation, :count)
    expect(response).to redirect_to(ai_assistant_path)
  end
end
