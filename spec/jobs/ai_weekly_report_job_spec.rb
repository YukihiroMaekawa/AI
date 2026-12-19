# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiWeeklyReportJob do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  it "is registered in the GoodJob cron schedule as a weekly Monday job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:ai_weekly_report] || cron["ai_weekly_report"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("AiWeeklyReportJob")
    expect(entry[:cron]).to eq("0 8 * * 1")
  end

  it "does nothing when the API key is not configured" do
    ENV.delete("GEMINI_API_KEY")
    generator_class = class_double(AiAssistant::WeeklyReportGenerator)
    allow(generator_class).to receive(:call)
    allow(described_class).to receive(:generator_class).and_return(generator_class)

    described_class.perform_now

    expect(generator_class).not_to have_received(:call)
  end

  it "delegates generation to the weekly report generator in a batch audit context" do
    ENV["GEMINI_API_KEY"] = "test-key"
    generator_class = class_double(AiAssistant::WeeklyReportGenerator)
    allow(generator_class).to receive(:call) do
      expect(AuditContext.channel).to eq("batch")
      expect(AuditContext.feature).to eq("ai_weekly_reports")
      expect(AuditContext.action).to eq("execute")
    end
    allow(described_class).to receive(:generator_class).and_return(generator_class)

    described_class.perform_now

    expect(generator_class).to have_received(:call)
  end
end
