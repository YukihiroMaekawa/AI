# frozen_string_literal: true

require "rails_helper"

RSpec.describe Webhooks::Dispatcher do
  # 発火側の契約（どのイベントをどの対象で呼ぶか）は
  # webhook_audit_contract_spec で検証する。ここでは配送作成と
  # 業務トランザクションへの参加を統合テストで担保する
  include ActiveJob::TestHelper

  # アプリのキューアダプタは GoodJob のため、enqueue の検証には
  # テストアダプタへ切り替える（終わったら戻す）
  before do
    @original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  after do
    ActiveJob::Base.queue_adapter = @original_adapter
  end

  def create_webhook(events:, enabled: true, name: "配送先")
    Webhook.create!(name: name, url: "https://example.com/hook", events: events, enabled: enabled)
  end

  it "creates an outbox delivery for each subscribed enabled webhook without enqueueing" do
    webhook = create_webhook(events: %w[product.created])
    create_webhook(events: %w[product.created], name: "配送先2")

    expect {
      expect {
        Webhooks::Dispatcher.call(event: "product.created", data: { "code" => "SKU-1" },
                                   subject_label: "商品 SKU-1")
      }.not_to have_enqueued_job(WebhookDeliveryJob)
    }.to change { WebhookDelivery.count }.by(2)

    delivery = webhook.webhook_deliveries.sole
    expect(delivery.event).to eq("product.created")
    expect(delivery.status).to eq("pending")
    expect(delivery.subject_label).to eq("商品 SKU-1")
    expect(delivery.payload["event"]).to eq("product.created")
    expect(delivery.payload["data"]).to eq({ "code" => "SKU-1" })
    expect(delivery.payload["occurred_at"]).to be_present
  end

  it "does not create deliveries for unsubscribed or disabled webhooks" do
    create_webhook(events: %w[order.created])
    create_webhook(events: %w[product.created], enabled: false, name: "無効な配送先")

    expect {
      Webhooks::Dispatcher.call(event: "product.created", data: {})
    }.not_to change { WebhookDelivery.count }
  end

  it "does nothing when no webhook exists" do
    expect {
      Webhooks::Dispatcher.call(event: "product.created", data: {})
    }.not_to change { WebhookDelivery.count }
  end

  it "model callbacks fire CRUD events for masters" do
    create_webhook(events: %w[product.created product.updated product.deleted])

    product = nil
    expect {
      product = create_product(code: "WHD-001", name: "発火商品", category: "テスト",
                                weight_grams: 100, packing_type: "small").product
    }.to change { WebhookDelivery.count }.by(1)
    delivery = WebhookDelivery.last
    expect(delivery.event).to eq("product.created")
    expect(delivery.payload.dig("data", "code")).to eq("WHD-001")

    expect {
      product.update!(name: "発火商品（更新）")
    }.to change { WebhookDelivery.count }.by(1)
    expect(WebhookDelivery.last.event).to eq("product.updated")
    expect(WebhookDelivery.last.payload.dig("data", "name")).to eq("発火商品（更新）")

    expect {
      product.destroy!
    }.to change { WebhookDelivery.count }.by(1)
    delivery = WebhookDelivery.last
    expect(delivery.event).to eq("product.deleted")
    # 削除イベントの data は削除直前の表現
    expect(delivery.payload.dig("data", "code")).to eq("WHD-001")
  end

  it "persists the outbox row with the business update and rolls both back together" do
    product = create_product(code: "WHD-002", name: "対象商品", category: "テスト",
                             weight_grams: 100, packing_type: "small").product
    create_webhook(events: %w[product.updated])

    expect {
      Product.transaction do
        product.update!(name: "未コミットの商品名")
      end
    }.to change { WebhookDelivery.count }.by(1)
    expect(WebhookDelivery.last.payload.dig("data", "name")).to eq("未コミットの商品名")

    expect {
      Product.transaction do
        product.update!(name: "ロールバックする商品名")
        raise ActiveRecord::Rollback
      end
    }.not_to change { WebhookDelivery.count }
    expect(product.reload.name).to eq("未コミットの商品名")
  end
end
