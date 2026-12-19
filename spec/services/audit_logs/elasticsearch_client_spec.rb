# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogs::ElasticsearchClient do
  let(:audit_log) do
    AuditLog.new(
      id: 42, channel: "screen", feature: "products", action: "update",
      result: "success", field_changes: { "name" => [ "Old", "New" ] },
      details: {}, created_at: Time.zone.parse("2026-12-01T10:00:00Z")
    )
  end

  it "is disabled and does not report a successful write without a URL" do
    client = described_class.new(url: nil)

    expect(client.enabled?).to be(false)
    expect(client.call(audit_log)).to be(false)
  end

  it "creates a mapped index and indexes all audit-log attributes by the log ID" do
    responses = [
      instance_double(Net::HTTPResponse, code: "404", body: ""),
      instance_double(Net::HTTPResponse, code: "200", body: ""),
      instance_double(Net::HTTPResponse, code: "201", body: "")
    ]
    requests = []
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request) do |request|
      requests << request
      responses.shift
    end
    allow(Net::HTTP).to receive(:new).and_return(http)
    client = described_class.new(url: "http://localhost:9200", index: "audit-logs")

    expect(client.call(audit_log)).to be(true)

    expect(requests.map(&:method)).to eq(%w[HEAD PUT PUT])
    expect(requests.last.path).to eq("/audit-logs/_doc/42")
    expect(JSON.parse(requests.last.body)).to include(
      "id" => 42, "channel" => "screen", "field_changes" => { "name" => [ "Old", "New" ] }
    )
    mapping = JSON.parse(requests.second.body).dig("mappings", "properties")
    expect(mapping.dig("created_at", "type")).to eq("date")
    expect(mapping.dig("feature", "type")).to eq("keyword")
    expect(mapping.dig("action", "type")).to eq("keyword")
    expect(mapping.dig("result", "type")).to eq("keyword")
    expect(mapping.dig("user_label", "type")).to eq("keyword")
  end

  it "raises when Elasticsearch rejects the document" do
    responses = [
      instance_double(Net::HTTPResponse, code: "200", body: ""),
      instance_double(Net::HTTPResponse, code: "500", body: "")
    ]
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request) { responses.shift }
    allow(Net::HTTP).to receive(:new).and_return(http)

    expect {
      described_class.new(url: "http://localhost:9200").call(audit_log)
    }.to raise_error(AuditLogs::ElasticsearchClient::Error, /HTTP 500/)
  end
end
