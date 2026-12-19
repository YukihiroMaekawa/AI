# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAnomalyExplanation do
  def build_explanation(attrs = {})
    described_class.new({
      kind: "payment_failures", detected_on: Date.new(2026, 12, 19),
      title: "決済失敗の急増", metrics: { "recent_count" => 3 },
      explanation: "原因候補です", model: "gemini-test",
      generated_at: Time.current
    }.merge(attrs))
  end

  it "is valid with a known kind" do
    expect(build_explanation).to be_valid
    expect(build_explanation.kind_label).to eq("決済失敗の急増")
  end

  it "rejects an unknown kind" do
    expect(build_explanation(kind: "unknown")).not_to be_valid
  end

  it "allows only one explanation per kind and day" do
    build_explanation.save!

    expect(build_explanation).not_to be_valid
    expect(build_explanation(detected_on: Date.new(2026, 12, 20))).to be_valid
  end
end
