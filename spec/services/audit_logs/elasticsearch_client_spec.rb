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
    expect(JSON.parse(requests.last.body)["created_at"]).to eq(audit_log.created_at.utc.iso8601(6))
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

  it "searches full text with selected conditions and returns page metadata" do
    response = instance_double(
      Net::HTTPResponse, code: "200",
      body: JSON.generate(
        hits: {
          total: { value: 21 },
          hits: [ { _source: audit_log.attributes } ]
        }
      )
    )
    request = nil
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request) do |sent_request|
      request = sent_request
      response
    end
    allow(Net::HTTP).to receive(:new).and_return(http)

    result = described_class.new(url: "http://localhost:9200").search(
      query: "商品 更新", feature: "products", channel: "screen",
      date_from: "2026-12-01", page: 2
    )

    body = JSON.parse(request.body)
    expect(request.path).to eq("/audit_logs/_search")
    expect(body["from"]).to eq(20)
    expect(body.dig("query", "bool", "must", 0, "simple_query_string", "query"))
      .to eq("商品 更新")
    expect(body.dig("query", "bool", "filter")).to include(
      { "term" => { "feature" => "products" } },
      { "term" => { "channel" => "screen" } }
    )
    expect(result[:logs].first.id).to eq(42)
    expect(result[:pagination]).to eq(page: 2, total_pages: 2, total_count: 21)
  end
end
