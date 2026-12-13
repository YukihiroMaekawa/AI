# frozen_string_literal: true

require "rails_helper"

# 画面用 Webhook シリアライザ（WebhookSerializer）の表示整形ルール。
# 一覧・フォーム・詳細の形と、送信履歴の時刻整形（未試行は nil）を担保する。
RSpec.describe WebhookSerializer do
  it "summary exposes the event count instead of the event list" do
    webhook = create_webhook(%w[product.created order.created])

    summary = WebhookSerializer.new(webhook).summary
    expect(summary[:name]).to eq(webhook.name)
    expect(summary[:events_count]).to eq(2)
    expect(summary).not_to have_key(:events)
    expect(summary).not_to have_key(:secret)
  end

  it "form includes events and secret for the edit screen" do
    webhook = create_webhook(%w[product.created])

    form = WebhookSerializer.new(webhook).form
    expect(form[:events]).to eq(%w[product.created])
    expect(form[:secret]).to eq(webhook.secret)
  end

  it "detail adds labels to each subscribed event" do
    webhook = create_webhook(%w[product.created])

    detail = WebhookSerializer.new(webhook).detail
    expect(detail[:events_with_labels]).to eq(
      [ { name: "product.created", label: Webhooks::EventCatalog.label_for("product.created") } ]
    )
  end

  it "delivery formats attempt times and keeps nil for a never-attempted delivery" do
    webhook = create_webhook(%w[product.created])
    # UTC 01:30 は日本時間 10:30。表示は業務タイムゾーン（Asia/Tokyo）で出す
    attempted_at = Time.utc(2026, 12, 1, 1, 30, 0)
    delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      subject_label: "商品 SKU-001", status: "failed", attempts_count: 1,
      last_response_code: 500, last_error: "HTTP 500", last_attempted_at: attempted_at
    )
    delivery.webhook_delivery_attempts.create!(
      attempt_number: 1, response_code: 500, error_message: "HTTP 500", succeeded: false
    )

    serialized = WebhookSerializer.delivery(delivery.reload)
    expect(serialized[:status_label]).to eq("失敗")
    expect(serialized[:last_attempted_at]).to eq("2026/12/01 10:30:00")
    expect(serialized[:attempts].size).to eq(1)
    expect(serialized[:attempts].first[:attempt_number]).to eq(1)
    expect(serialized[:attempts].first[:succeeded]).to eq(false)

    never_attempted = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      subject_label: "商品 SKU-002", status: "pending", attempts_count: 0
    )
    expect(WebhookSerializer.delivery(never_attempted)[:last_attempted_at]).to be_nil
  end
end
