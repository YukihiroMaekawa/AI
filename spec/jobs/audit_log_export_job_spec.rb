# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogExportJob do
  it "exports the persisted audit log through the Elasticsearch client" do
    audit_log = AuditLog.create!(
      channel: "screen", feature: "products", action: "index", result: "success"
    )
    client = class_double(AuditLogs::ElasticsearchClient)
    stub_const("AuditLogs::ElasticsearchClient", client)
    allow(client).to receive(:call).and_return(true)
    expect(AuditLogs::ElasticsearchBroadcaster).to receive(:call)
      .with(have_attributes(id: audit_log.id))

    described_class.perform_now(audit_log.id)

    expect(client).to have_received(:call).with(have_attributes(id: audit_log.id))
  end

  it "keeps the audit row and surfaces an export failure to the job backend" do
    audit_log = AuditLog.create!(
      channel: "screen", feature: "products", action: "index", result: "success"
    )
    allow(AuditLogs::ElasticsearchClient).to receive(:call).and_raise(
      AuditLogs::ElasticsearchClient::Error, "Elasticsearch unavailable"
    )

    expect { described_class.perform_now(audit_log.id) }
      .to raise_error(AuditLogs::ElasticsearchClient::Error)
    expect(AuditLog.exists?(audit_log.id)).to be(true)
  end

  it "does not broadcast when Elasticsearch export returns false" do
    audit_log = AuditLog.create!(
      channel: "screen", feature: "products", action: "index", result: "success"
    )
    allow(AuditLogs::ElasticsearchClient).to receive(:call).and_return(false)
    expect(AuditLogs::ElasticsearchBroadcaster).not_to receive(:call)

    described_class.perform_now(audit_log.id)
  end
end
