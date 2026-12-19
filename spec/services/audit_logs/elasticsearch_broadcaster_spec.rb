# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogs::ElasticsearchBroadcaster do
  it "broadcasts only the audit log ID to the Elasticsearch stream" do
    audit_log = instance_double(AuditLog, id: 42)

    expect(ActionCable.server).to receive(:broadcast).with(
      described_class::STREAM, { id: 42 }
    )

    described_class.call(audit_log)
  end

  it "does not raise when broadcasting fails" do
    audit_log = instance_double(AuditLog, id: 42)
    allow(ActionCable.server).to receive(:broadcast).and_raise(Redis::ConnectionError, "refused")

    expect { described_class.call(audit_log) }.not_to raise_error
  end
end
