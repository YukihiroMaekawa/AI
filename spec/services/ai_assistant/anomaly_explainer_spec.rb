# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::AnomalyExplainer do
  let(:admin) { ai_admin }
  let(:client) do
    instance_double(AiAssistant::GeminiClient, enabled?: true, model: "gemini-test")
  end
  let(:anomaly) do
    { kind: "payment_failures", title: "決済失敗の急増", recent_count: 3,
      previous_count: 1, window_days: 7,
      breakdown: [ { label: "カードが拒否されました", count: 3 } ], detail: nil }
  end
  let(:detector) { class_double(AiAssistant::AnomalyDetector, call: [ anomaly ]) }

  def stub_gemini_text(text)
    allow(client).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "parts" => [ { "text" => text } ] } } ] }
    )
  end

  it "generates and saves an explanation from the detected metrics" do
    stub_gemini_text("原因候補です")

    explanation = described_class.call(kind: "payment_failures", user: admin,
                                       client: client, detector: detector)

    expect(explanation).to have_attributes(
      kind: "payment_failures", detected_on: Time.zone.today,
      title: "決済失敗の急増", explanation: "原因候補です", model: "gemini-test"
    )
    expect(explanation.metrics["recent_count"]).to eq(3)
    expect(client).to have_received(:generate_content)
      .with(hash_including(tools: []))
  end

  it "returns the existing explanation for the same kind and day" do
    stub_gemini_text("再生成された説明")
    existing = AiAnomalyExplanation.create!(
      kind: "payment_failures", detected_on: Time.zone.today,
      title: "決済失敗の急増", metrics: {}, explanation: "既存の説明",
      model: "gemini-test", generated_at: Time.current
    )

    result = described_class.call(kind: "payment_failures", user: admin,
                                  client: client, detector: detector)

    expect(result).to eq(existing)
    expect(client).not_to have_received(:generate_content)
  end

  it "raises when the kind is not currently detected" do
    allow(detector).to receive(:call).and_return([])

    expect {
      described_class.call(kind: "payment_failures", user: admin,
                           client: client, detector: detector)
    }.to raise_error(described_class::NotDetected)
  end

  it "raises a Gemini error when the response has no text" do
    stub_gemini_text("")

    expect {
      described_class.call(kind: "payment_failures", user: admin,
                           client: client, detector: detector)
    }.to raise_error(AiAssistant::GeminiClient::Error)
  end
end
