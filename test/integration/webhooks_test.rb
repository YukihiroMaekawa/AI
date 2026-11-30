# frozen_string_literal: true

require "test_helper"

# Webhook 管理画面（登録・編集・削除・履歴）と、業務イベントの発火を
# 実際の経路（画面・API・引当・CSV取込）で確認する統合テスト。
class WebhooksIntegrationTest < ActionDispatch::IntegrationTest
  API_KEY = "<redacted>"

  setup do
    @original_keys = ENV["ORDER_API_KEYS"]
    ENV["ORDER_API_KEYS"] = API_KEY
  end

  teardown do
    if @original_keys.nil?
      ENV.delete("ORDER_API_KEYS")
    else
      ENV["ORDER_API_KEYS"] = @original_keys
    end
  end

  def auth_headers
    { "Authorization" => "Bearer #{API_KEY}" }
  end

  def create_webhook(events, name: "テスト連携先")
    Webhook.create!(name: name, url: "https://example.com/hook", events: events)
  end

  # ---- 管理画面 ----

  test "index lists webhooks" do
    webhook = create_webhook(%w[product.created order.created])
    get webhooks_path
    assert_response :success
    assert_match webhook.name, response.body
    assert_match "webhooks/index", response.body
  end

  test "new renders the form with event groups" do
    get new_webhook_path
    assert_response :success
    assert_match "product.created", response.body
    assert_match "業務処理", response.body
  end

  test "create with valid params registers a webhook with an auto-generated secret" do
    assert_difference "Webhook.count", 1 do
      post webhooks_path, params: { webhook: {
        name: "新規連携先", url: "https://example.com/new", enabled: true,
        events: %w[order.created shipment.completed]
      } }
    end
    webhook = Webhook.last
    assert_redirected_to webhook_path(webhook)
    assert_equal %w[order.created shipment.completed], webhook.events
    assert webhook.secret.present?
  end

  test "create with invalid params does not save" do
    assert_no_difference "Webhook.count" do
      post webhooks_path, params: { webhook: {
        name: "", url: "not-a-url", enabled: true, events: %w[order.created]
      } }
    end
    assert_redirected_to new_webhook_path
  end

  test "update changes name, url, enabled and events" do
    webhook = create_webhook(%w[order.created])
    patch webhook_path(webhook), params: { webhook: {
      name: "変更後", url: "https://example.com/changed", enabled: false,
      events: %w[stock.updated]
    } }
    assert_redirected_to webhook_path(webhook)
    webhook.reload
    assert_equal "変更後", webhook.name
    assert_equal "https://example.com/changed", webhook.url
    assert_not webhook.enabled
    assert_equal %w[stock.updated], webhook.events
  end

  test "update with invalid params does not save" do
    webhook = create_webhook(%w[order.created])
    patch webhook_path(webhook), params: { webhook: {
      name: "", url: "not-a-url", events: %w[order.created]
    } }
    assert_redirected_to edit_webhook_path(webhook)
    assert_equal "テスト連携先", webhook.reload.name
  end

  test "show displays a delivery that has never been attempted" do
    webhook = create_webhook(%w[product.created])
    webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      subject_label: "商品 SKU-002", status: "pending", attempts_count: 0
    )

    get webhook_path(webhook)
    assert_response :success
    assert_match "商品 SKU-002", response.body
    assert_match '"last_attempted_at":null', response.body
  end

  test "destroy removes the webhook" do
    webhook = create_webhook(%w[order.created])
    assert_difference "Webhook.count", -1 do
      delete webhook_path(webhook)
    end
    assert_redirected_to webhooks_path
  end

  test "regenerate_secret replaces the secret" do
    webhook = create_webhook(%w[order.created])
    old_secret = webhook.secret
    post regenerate_secret_webhook_path(webhook)
    assert_redirected_to webhook_path(webhook)
    assert_not_equal old_secret, webhook.reload.secret
  end

  test "show displays webhook detail and delivery history" do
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
    assert_response :success
    assert_match webhook.secret, response.body
    assert_match "商品 SKU-001", response.body
    assert_match "失敗", response.body
    assert_match "HTTP 500", response.body
  end

  # ---- 発火（実際の経路） ----

  test "product creation from the screen fires product.created" do
    webhook = create_webhook(%w[product.created])
    assert_difference "WebhookDelivery.count", 1 do
      post products_path, params: { product: {
        code: "WHF-001", name: "画面商品", category: "食品", weight_grams: 100, packing_type: "small"
      } }
    end
    delivery = webhook.webhook_deliveries.sole
    assert_equal "product.created", delivery.event
    assert_equal "WHF-001", delivery.payload.dig("data", "code")
  end

  test "order creation via API fires order.created" do
    webhook = create_webhook(%w[order.created])
    assert_difference "WebhookDelivery.count", 1 do
      post api_v1_orders_path,
           params: {
             order_number: "WHF-API-001", recipient_name: "連携太郎",
             recipient_address: "東京都千代田区9-9-9", delivery_date: "2026-12-25",
             lines: [ { product_code: "SKU-001", quantity: 2 } ]
           },
           headers: auth_headers, as: :json
    end
    assert_response :created
    delivery = webhook.webhook_deliveries.sole
    assert_equal "order.created", delivery.event
    assert_equal "WHF-API-001", delivery.payload.dig("data", "order_number")
  end

  test "order cancel via API fires order.cancelled" do
    webhook = create_webhook(%w[order.cancelled])
    order = create_order_with_line(order_number: "WHF-API-002", product: products(:one), quantity: 1)
    assert_difference "WebhookDelivery.count", 1 do
      delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    end
    assert_response :success
    assert_equal "order.cancelled", webhook.webhook_deliveries.sole.event
  end

  test "allocation from the screen fires allocation.created" do
    webhook = create_webhook(%w[allocation.created])
    order = create_order_with_line(
      order_number: "WHF-ALLOC-001", product: products(:one), quantity: 5,
      recipient_name: "引当太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    assert_difference "WebhookDelivery.count", 1 do
      post order_allocation_path(order)
    end
    assert_redirected_to orders_path
    delivery = webhook.webhook_deliveries.sole
    assert_equal "allocation.created", delivery.event
    assert_equal "WHF-ALLOC-001", delivery.payload.dig("data", "order_number")
    assert_equal 5, delivery.payload.dig("data", "allocations", 0, "quantity")
  end

  test "orders imported from CSV fire order.created" do
    webhook = create_webhook(%w[order.created])
    file = Rack::Test::UploadedFile.new(
      Rails.root.join("test/fixtures/files/orders.csv"), "text/csv"
    )
    post import_orders_path, params: { file: file }
    batch = BatchRun.last
    assert_difference "WebhookDelivery.count", 2 do
      CsvImportJob.perform_now(batch.id)
    end
    events = webhook.webhook_deliveries.map { |d| d.payload.dig("data", "order_number") }
    # 取込めた2件とも発火していること（片方だけでは、もう片方の発火漏れを検出できない）
    assert_includes events, "ORD-CSV-001"
    assert_includes events, "ORD-CSV-002"
  end
end
