# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::WeeklyReportGenerator do
  let(:client) do
    instance_double(AiAssistant::GeminiClient, enabled?: true, model: "gemini-test")
  end
  let(:metrics_builder) { class_double(AiAssistant::WeeklyReportMetrics) }
  let(:metrics) do
    {
      "period" => { "start" => "2026-12-07", "end" => "2026-12-13" },
      "sales" => { "amount_including_tax" => 1100 },
      "inventory" => { "total_quantity" => 5 },
      "inquiries" => { "received_count" => 1 }
    }
  end

  before do
    allow(metrics_builder).to receive(:call).and_return(metrics)
    allow(client).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "parts" => [ { "text" => "週次要約です" } ] } } ] }
    )
  end

  it "targets the previous Monday to Sunday" do
    expect(described_class.target_period(reference_date: Date.new(2026, 12, 14)))
      .to eq([ Date.new(2026, 12, 7), Date.new(2026, 12, 13) ])
    expect(described_class.target_period(reference_date: Date.new(2026, 12, 16)))
      .to eq([ Date.new(2026, 12, 7), Date.new(2026, 12, 13) ])
  end

  it "aggregates first, asks Gemini only to write, and saves the report" do
    report = described_class.call(reference_date: Date.new(2026, 12, 14),
                                  client: client, metrics_builder: metrics_builder)

    expect(report.period_start).to eq(Date.new(2026, 12, 7))
    expect(report.period_end).to eq(Date.new(2026, 12, 13))
    expect(report.summary).to eq("週次要約です")
    expect(report.metrics).to eq(metrics)
    expect(report.model).to eq("gemini-test")
    expect(metrics_builder).to have_received(:call).with(
      period_start: Date.new(2026, 12, 7),
      period_end: Date.new(2026, 12, 13),
      generated_at: be_within(1.second).of(report.generated_at)
    )
    expect(client).to have_received(:generate_content) do |contents:, system_instruction:, tools:|
      expect(tools).to eq([])
      expect(system_instruction).to include("JSONに無い数字")
      expect(contents.dig(0, :parts, 0, :text)).to include('"amount_including_tax": 1100')
    end
  end

  it "returns the existing report without calling Gemini again" do
    existing = AiWeeklyReport.create!(
      period_start: Date.new(2026, 12, 7), period_end: Date.new(2026, 12, 13),
      summary: "既存", metrics: metrics, model: "gemini-test",
      generated_at: Time.current
    )

    report = described_class.call(reference_date: Date.new(2026, 12, 14),
                                  client: client, metrics_builder: metrics_builder)

    expect(report).to eq(existing)
    expect(client).not_to have_received(:generate_content)
  end

  it "does not save a report when Gemini returns no text" do
    allow(client).to receive(:generate_content).and_return({ "candidates" => [] })

    expect {
      described_class.call(reference_date: Date.new(2026, 12, 14),
                           client: client, metrics_builder: metrics_builder)
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error|
      expect(error.kind).to eq(:empty_response)
    }
    expect(AiWeeklyReport.count).to eq(0)
  end

  it "stops without saving when the API key is not configured" do
    disabled_client = AiAssistant::GeminiClient.new(api_key: nil)

    expect {
      described_class.call(reference_date: Date.new(2026, 12, 14),
                           client: disabled_client, metrics_builder: metrics_builder)
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error|
      expect(error.kind).to eq(:not_configured)
    }
    expect(AiWeeklyReport.count).to eq(0)
  end
end
