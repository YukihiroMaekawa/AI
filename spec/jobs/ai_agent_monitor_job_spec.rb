# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAgentMonitorJob do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  it "is registered as a daily GoodJob cron task" do
    entry = Rails.application.config.good_job.cron[:ai_agent_monitor]

    expect(entry[:class]).to eq("AiAgentMonitorJob")
    expect(entry[:cron]).to eq("0 5 * * *")
  end

  it "does not inspect or create requests when the API key is missing" do
    ENV.delete("GEMINI_API_KEY")
    monitor = class_double(AiAgent::Monitor)
    allow(monitor).to receive(:call)
    allow(described_class).to receive(:monitor_class).and_return(monitor)

    expect { described_class.perform_now }.not_to change(AiAgentRequest, :count)
    expect(monitor).not_to have_received(:call)
  end

  it "runs the monitor in the AI agent batch audit context" do
    ENV["GEMINI_API_KEY"] = "test-key"
    monitor = class_double(AiAgent::Monitor)
    allow(monitor).to receive(:call) do
      expect(AuditContext.channel).to eq("batch")
      expect(AuditContext.feature).to eq("ai_agent_requests")
      expect(AuditContext.action).to eq("create")
    end
    allow(described_class).to receive(:monitor_class).and_return(monitor)

    described_class.perform_now

    expect(monitor).to have_received(:call)
  end
end
