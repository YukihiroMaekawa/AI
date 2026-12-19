# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogs::DynamodbItem do
  include AuthenticationHelpers

  let(:operator) { create_user_with_screens(%w[products]) }
  let(:log) do
    AuditLog.record!(
      channel: "screen", feature: "products", action: "update",
      subject: products(:one), ip_address: "192.0.2.1", http_method: "PATCH",
      path: "/products/1", status_code: 302,
      changes: { "name" => %w[旧 新] }, details: { "k" => "v" }, user: operator
    )
  end

  it "uses feature as the partition key and created_at + id as the sort key" do
    item = described_class.call(log)

    expect(item["feature"]).to eq("products")
    expect(item["created_at"]).to eq(
      "#{log.created_at.utc.iso8601(6)}##{log.id.to_s.rjust(20, '0')}"
    )
  end

  it "carries every audit log attribute" do
    item = described_class.call(log)

    expect(item).to include(
      "audit_log_id" => log.id, "user_id" => operator.id,
      "user_label" => operator.label, "channel" => "screen",
      "action" => "update", "result" => "success", "subject_type" => "Product",
      "subject_id" => products(:one).id, "ip_address" => "192.0.2.1",
      "http_method" => "PATCH", "path" => "/products/1", "status_code" => 302,
      "field_changes" => { "name" => %w[旧 新] }, "details" => { "k" => "v" }
    )
  end

  it "omits attributes that have no value so non-user rows stay out of the user index" do
    item = described_class.call(
      AuditLog.record!(channel: "batch", feature: "batch_runs", action: "execute")
    )

    expect(item.keys).not_to include("user_id", "subject_id", "path")
  end
end
