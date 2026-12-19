# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiWeeklyReport do
  def build_report(attrs = {})
    described_class.new({
      period_start: Date.new(2026, 12, 7), period_end: Date.new(2026, 12, 13),
      summary: "要約", metrics: {}, model: "gemini-test", generated_at: Time.current
    }.merge(attrs))
  end

  it "labels the target period" do
    expect(build_report.period_label).to eq("2026/12/07〜2026/12/13")
  end

  it "rejects a period whose end is before its start" do
    report = build_report(period_end: Date.new(2026, 12, 6))

    expect(report).not_to be_valid
    expect(report.errors[:period_end]).to be_present
  end

  it "keeps one report per target period" do
    build_report.save!
    duplicate = build_report

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:period_start]).to be_present
  end
end
