# frozen_string_literal: true

require "rails_helper"

# Webhook 管理画面（登録・編集・削除・履歴）と、業務イベントの発火を
# 実際の経路（画面・API・引当・CSV取込）で確認する統合テスト。
RSpec.describe "Webhooks" do
  include ApiKeyAuth

  # このファイルでは従来どおりのキー値を使う
  def api_keys
    "<redacted>"
  end

  # ---- 管理画面 ----

  it "index lists webhooks" do
    webhook = create_webhook(%w[product.created order.created])
    get webhooks_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include(webhook.name)
    expect(response.body).to include("webhooks/index")
  end

  it "new renders the form with event groups" do
    get new_webhook_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("product.created")
    expect(response.body).to include("業務処理")
  end

  it "create with valid params registers a webhook with an auto-generated secret" do
    expect {
      post webhooks_path, params: { webhook: {
        name: "新規連携先", url: "https://example.com/new", enabled: true,
        events: %w[order.created shipment.completed]
      } }
    }.to change { Webhook.count }.by(1)
    webhook = Webhook.last
    expect(response).to redirect_to(webhook_path(webhook))
    expect(webhook.events).to eq(%w[order.created shipment.completed])
    expect(webhook.secret).to be_present
  end

  it "create with invalid params does not save" do
    expect {
      post webhooks_path, params: { webhook: {
        name: "", url: "not-a-url", enabled: true, events: %w[order.created]
      } }
    }.not_to change { Webhook.count }
    expect(response).to redirect_to(new_webhook_path)
  end

  it "update changes name, url, enabled and events" do
    webhook = create_webhook(%w[order.created])
    patch webhook_path(webhook), params: { webhook: {
      name: "変更後", url: "https://example.com/changed", enabled: false,
      events: %w[stock.updated]
    } }
    expect(response).to redirect_to(webhook_path(webhook))
    webhook.reload
    expect(webhook.name).to eq("変更後")
    expect(webhook.url).to eq("https://example.com/changed")
    expect(webhook.enabled).to be_falsey
    expect(webhook.events).to eq(%w[stock.updated])
  end

  it "update with invalid params does not save" do
    webhook = create_webhook(%w[order.created])
    patch webhook_path(webhook), params: { webhook: {
      name: "", url: "not-a-url", events: %w[order.created]
    } }
    expect(response).to redirect_to(edit_webhook_path(webhook))
    expect(webhook.reload.name).to eq("テスト連携先")
  end

  it "show displays a delivery that has never been attempted" do
    webhook = create_webhook(%w[product.created])
    webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      subject_label: "商品 SKU-002", status: "pending", attempts_count: 0
    )

    get webhook_path(webhook)
    expect(response).to have_http_status(:success)
    expect(response.body).to include("商品 SKU-002")
    expect(response.body).to include('"last_attempted_at":null')
    expect(response.body).to include('"pending_deliveries_count":1')
  end

  it "destroy removes the webhook" do
    webhook = create_webhook(%w[order.created])
    expect {
      delete webhook_path(webhook)
    }.to change { Webhook.count }.by(-1)
    expect(response).to redirect_to(webhooks_path)
  end

  it "regenerate_secret replaces the secret" do
    webhook = create_webhook(%w[order.created])
    old_secret = webhook.secret
    post regenerate_secret_webhook_path(webhook)
    expect(response).to redirect_to(webhook_path(webhook))
    expect(webhook.reload.secret).not_to eq(old_secret)
  end

  it "show displays webhook detail and delivery history" do
    webhook = create_webhook(%w[product.created])
    delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      subject_label: "商品 SKU-001", status: "failed", attempts_count: 4,
      last_response_code: 500, last_error: "HTTP 500", last_attempted_at: Time.current
    )
    delivery.webhook_delivery_attempts.create!(
      attempt_number: 1, response_code: 500, error_message: "HTTP 500", succeeded: false
    )

    get webhook_path(webhook)
    expect(response).to have_http_status(:success)
    expect(response.body).to include(webhook.secret)
    expect(response.body).to include("商品 SKU-001")
    expect(response.body).to include("失敗")
    expect(response.body).to include("HTTP 500")
  end

  # ---- 発火（実際の経路） ----

  it "product creation from the screen fires product.created" do
    webhook = create_webhook(%w[product.created])
    expect {
      post products_path, params: { product: {
        code: "WHF-001", name: "画面商品",
        product_variants_attributes: [ {
          sales_code: "WHF-001", sku: "WHF-001",
          product_registry_attributes: { category: "食品", weight_grams: 100,
                                         packing_type: "small" }
        } ]
      } }
    }.to change { WebhookDelivery.count }.by(1)
    delivery = webhook.webhook_deliveries.sole
    expect(delivery.event).to eq("product.created")
    expect(delivery.payload.dig("data", "code")).to eq("WHF-001")
  end

  it "order creation via API fires order.created" do
    webhook = create_webhook(%w[order.created])
    expect {
      post api_v1_orders_path,
           params: {
             order_number: "WHF-API-001", customer_code: "CUS-001", used_points: 0,
             recipient_name: "連携太郎",
             recipient_address: "東京都千代田区9-9-9", delivery_date: "2026-12-25",
             payment_method: "credit_card",
             lines: [ { sales_code: "SKU-001", quantity: 2 } ]
           },
           headers: auth_headers, as: :json
    }.to change { WebhookDelivery.count }.by(1)
    expect(response).to have_http_status(:created)
    delivery = webhook.webhook_deliveries.sole
    expect(delivery.event).to eq("order.created")
    expect(delivery.payload.dig("data", "order_number")).to eq("WHF-API-001")
  end

  it "order cancel via API fires order.cancelled" do
    webhook = create_webhook(%w[order.cancelled])
    order = create_order_with_line(order_number: "WHF-API-002", product: products(:one), quantity: 1)
    expect {
      delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    }.to change { WebhookDelivery.count }.by(1)
    expect(response).to have_http_status(:success)
    expect(webhook.webhook_deliveries.sole.event).to eq("order.cancelled")
  end

  it "allocation from the screen fires allocation.created" do
    webhook = create_webhook(%w[allocation.created])
    order = create_order_with_line(
      order_number: "WHF-ALLOC-001", product: products(:one), quantity: 5,
      recipient_name: "引当太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    expect {
      post order_allocation_path(order)
    }.to change { WebhookDelivery.count }.by(1)
    expect(response).to redirect_to(orders_path)
    delivery = webhook.webhook_deliveries.sole
    expect(delivery.event).to eq("allocation.created")
    expect(delivery.payload.dig("data", "order_number")).to eq("WHF-ALLOC-001")
    expect(delivery.payload.dig("data", "allocations", 0, "quantity")).to eq(5)
  end

  # ---- 手動再送 ----

  it "resend creates a new outbox delivery with the same payload" do
    webhook = create_webhook(%w[product.created])
    payload = { "event" => "product.created",
                "occurred_at" => "2026-12-13T00:00:00.000Z",
                "data" => { "code" => "SKU-001" } }
    delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: payload,
      subject_label: "商品 SKU-001", status: "failed", attempts_count: 4,
      last_response_code: 500, last_error: "HTTP 500", last_attempted_at: Time.current
    )

    original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    begin
      clear_enqueued_jobs
      expect {
        post resend_webhook_delivery_path(webhook, delivery)
      }.to change { WebhookDelivery.count }.by(1)
      expect(enqueued_jobs.map { |job| job["job_class"] }).not_to include("WebhookDeliveryJob")
    ensure
      ActiveJob::Base.queue_adapter = original_adapter
    end

    expect(response).to redirect_to(webhook_path(webhook))
    resent = webhook.webhook_deliveries.order(:id).last
    expect(resent.id).not_to eq(delivery.id)
    expect(resent.event).to eq("product.created")
    expect(resent.payload).to eq(payload)
    expect(resent.subject_label).to eq("商品 SKU-001")
    expect(resent.status).to eq("pending")
    expect(resent.attempts_count).to eq(0)
    # 元の配送と履歴はそのまま残る
    expect(delivery.reload.status).to eq("failed")
  end

  it "resend refuses a succeeded delivery" do
    webhook = create_webhook(%w[product.created])
    delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      status: "succeeded", attempts_count: 1, delivered_at: Time.current
    )

    expect {
      post resend_webhook_delivery_path(webhook, delivery)
    }.not_to change { WebhookDelivery.count }
    expect(response).to redirect_to(webhook_path(webhook))
  end

  it "resend refuses a pending delivery" do
    webhook = create_webhook(%w[product.created])
    delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      status: "pending", attempts_count: 1
    )

    expect {
      post resend_webhook_delivery_path(webhook, delivery)
    }.not_to change { WebhookDelivery.count }
    expect(response).to redirect_to(webhook_path(webhook))
  end

  it "resend records an audit log row" do
    webhook = create_webhook(%w[product.created])
    delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      subject_label: "商品 SKU-001", status: "failed", attempts_count: 4
    )

    post resend_webhook_delivery_path(webhook, delivery)

    log = AuditLog.where(feature: "webhooks", action: "resend").last
    expect(log).to be_present
    expect(log.channel).to eq("screen")
    expect(log.result).to eq("success")
  end

  it "orders imported from CSV fire order.created" do
    webhook = create_webhook(%w[order.created])
    file = Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files/orders.csv"), "text/csv"
    )
    post import_orders_path, params: { file: file }
    batch = BatchRun.last
    expect {
      CsvImportJob.perform_now(batch.id)
    }.to change { WebhookDelivery.count }.by(2)
    events = webhook.webhook_deliveries.map { |d| d.payload.dig("data", "order_number") }
    # 取込めた2件とも発火していること（片方だけでは、もう片方の発火漏れを検出できない）
    expect(events).to include("ORD-CSV-001")
    expect(events).to include("ORD-CSV-002")
  end
end
