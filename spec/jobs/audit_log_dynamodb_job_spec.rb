# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogDynamodbJob do
  let(:log) { AuditLog.record!(channel: "screen", feature: "products", action: "index") }
  let(:client) { instance_double(AuditLogs::DynamodbClient, enabled?: true) }

  it "puts the audit log item through the client" do
    expect(client).to receive(:put).with(AuditLogs::DynamodbItem.call(log))

    described_class.new.perform(log.id, client: client)
  end

  it "does nothing when the external save is disabled" do
    allow(client).to receive(:enabled?).and_return(false)
    expect(client).not_to receive(:put)

    described_class.new.perform(log.id, client: client)
  end

  it "does nothing when the audit log no longer exists" do
    expect(client).not_to receive(:put)

    described_class.new.perform(0, client: client)
  end

  it "does not raise out of the job when the client fails" do
    allow(AuditLogs::DynamodbClient).to receive(:new).and_return(client)
    allow(client).to receive(:put).and_raise(AuditLogs::DynamodbClient::Error, "boom")
    allow(Rails.logger).to receive(:error)

    expect { described_class.perform_now(log.id) }.not_to raise_error
  end
end
