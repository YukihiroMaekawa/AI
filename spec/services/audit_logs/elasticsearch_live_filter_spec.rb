# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogs::ElasticsearchLiveFilter do
  let(:log) do
    AuditLog.new(
      feature: "products", channel: "screen", action: "updated", result: "success",
      subject_label: "商品 A", user_label: "担当者", path: "/products/1",
      field_changes: { "name" => [ "旧商品", "新商品" ] }, details: {},
      created_at: Time.zone.parse("2026-12-01 10:00:00")
    )
  end

  it "matches the same feature, channel, date and text filters used by the screen" do
    filter = described_class.new(
      query: "旧商品", feature: "products", channel: "screen",
      date_from: "2026-12-01", date_to: "2026-12-01"
    )

    expect(filter.matches?(log)).to be(true)
  end

  it "rejects a log that does not match a selected feature" do
    filter = described_class.new(feature: "orders")

    expect(filter.matches?(log)).to be(false)
  end

  it "rejects a log that does not match the selected channel" do
    filter = described_class.new(channel: "api")

    expect(filter.matches?(log)).to be(false)
  end

  it "rejects a log outside the selected date range" do
    filter = described_class.new(date_from: "2026-12-02")

    expect(filter.matches?(log)).to be(false)
  end

  it "rejects a log that does not match the full-text query" do
    filter = described_class.new(query: "missing")

    expect(filter.matches?(log)).to be(false)
  end

  it "ignores unsupported structured filter values like Elasticsearch search" do
    filter = described_class.new(feature: "unknown", channel: "unknown")

    expect(filter.matches?(log)).to be(true)
  end
end
