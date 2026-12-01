# frozen_string_literal: true

require "rails_helper"

RSpec.describe WebhookDispatcher do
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

  it "creates a delivery and enqueues a job for each subscribed enabled webhook" do
    webhook = create_webhook(events: %w[product.created])
    create_webhook(events: %w[product.created], name: "配送先2")

    expect {
      expect {
        WebhookDispatcher.dispatch(event: "product.created", data: { "code" => "SKU-1" },
                                   subject_label: "商品 SKU-1")
      }.to have_enqueued_job(WebhookDeliveryJob).exactly(2).times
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
      expect {
        WebhookDispatcher.dispatch(event: "product.created", data: {})
      }.not_to have_enqueued_job(WebhookDeliveryJob)
    }.not_to change { WebhookDelivery.count }
  end

  it "does nothing when no webhook exists" do
    expect {
      WebhookDispatcher.dispatch(event: "product.created", data: {})
    }.not_to change { WebhookDelivery.count }
  end

  it "model callbacks fire CRUD events for masters" do
    create_webhook(events: %w[product.created product.updated product.deleted])

    product = nil
    expect {
      product = Product.create!(code: "WHD-001", name: "発火商品", category: "テスト",
                                weight_grams: 100, packing_type: "small")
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

  it "order cancel via status change fires order.cancelled, not order.updated" do
    create_webhook(events: %w[order.created order.updated order.cancelled])
    product = Product.create!(code: "WHD-002", name: "発火商品2", category: "テスト",
                              weight_grams: 100, packing_type: "small")
    order = create_order_with_line(order_number: "WHD-ORD-001", product: product, quantity: 1)
    expect(WebhookDelivery.last.event).to eq("order.created")

    expect {
      order.update!(status: "cancelled")
    }.to change { WebhookDelivery.count }.by(1)
    expect(WebhookDelivery.last.event).to eq("order.cancelled")
  end

  it "order content update fires order.updated but status-only transition does not" do
    create_webhook(events: %w[order.updated])
    product = Product.create!(code: "WHD-003", name: "発火商品3", category: "テスト",
                              weight_grams: 100, packing_type: "small")
    order = create_order_with_line(order_number: "WHD-ORD-002", product: product, quantity: 1)

    expect {
      order.update!(recipient_name: "変更後太郎")
    }.to change { WebhookDelivery.count }.by(1)

    # 明細だけの変更（update_with_lines）でも発火する
    expect {
      order.update_with_lines({}, [ { product_id: product.id, quantity: 5 } ])
    }.to change { WebhookDelivery.count }.by(1)
    expect(WebhookDelivery.last.payload.dig("data", "lines", 0, "quantity")).to eq(5)

    expect {
      order.update!(status: "allocated")
    }.not_to change { WebhookDelivery.count }
  end

  it "packing, slip export, inspection and shipment fire their business events" do
    create_webhook(events: %w[packing.completed slip_export.completed
                              inspection.completed shipment.completed])
    stocked = create_stocked_product(code: "WHD-005", quantity: 10)
    order = create_order_with_line(order_number: "WHD-ORD-004", product: stocked[:product], quantity: 2)
    OrderAllocator.new(order, warehouse: stocked[:warehouse]).allocate!

    expect {
      BoxPacker.new(order.reload).pack!
    }.to change { WebhookDelivery.where(event: "packing.completed").count }.by(1)
    packing_delivery = WebhookDelivery.find_by!(event: "packing.completed")
    expect(packing_delivery.payload.dig("data", "packing_run_id")).to be_present
    slip_number = packing_delivery.payload.dig("data", "boxes", 0, "slip_number")
    expect(slip_number).to be_present

    box = order.reload.shipment_boxes.sole
    run = box.packing_run
    Dir.mktmpdir do |dir|
      expect {
        SlipExporter.new(run, root_dir: dir).export!
      }.to change { WebhookDelivery.where(event: "slip_export.completed").count }.by(1)
    end
    export_delivery = WebhookDelivery.find_by!(event: "slip_export.completed")
    expect(export_delivery.payload.dig("data", "packing_run_id")).to eq(run.id)

    allocation = order.allocations.sole
    expect {
      result = InspectionVerifier.new(box).verify(allocation.qr_payload, stocked[:shelf].qr_payload)
      expect(result[:result]).to eq("ok")
    }.to change { WebhookDelivery.where(event: "inspection.completed").count }.by(1)
    inspection_delivery = WebhookDelivery.find_by!(event: "inspection.completed")
    expect(inspection_delivery.payload.dig("data", "slip_number")).to eq(slip_number)

    expect {
      BoxShipper.new(box.reload).ship!
    }.to change { WebhookDelivery.where(event: "shipment.completed").count }.by(1)
    shipment_delivery = WebhookDelivery.find_by!(event: "shipment.completed")
    expect(shipment_delivery.payload.dig("data", "slip_number")).to eq(slip_number)
    expect(shipment_delivery.payload.dig("data", "status")).to eq("shipped")
  end

  it "stock internal updates from allocation do not fire stock.updated" do
    create_webhook(events: %w[stock.created stock.updated allocation.created])
    stocked = create_stocked_product(code: "WHD-004", quantity: 10)
    expect(WebhookDelivery.last.event).to eq("stock.created")

    order = create_order_with_line(order_number: "WHD-ORD-003", product: stocked[:product], quantity: 3)
    expect {
      expect {
        OrderAllocator.new(order, warehouse: stocked[:warehouse]).allocate!
      }.not_to change { WebhookDelivery.where(event: "stock.updated").count }
    }.to change { WebhookDelivery.where(event: "allocation.created").count }.by(1)

    # 在庫そのものの編集（数量変更）は発火する
    expect {
      stocked[:stock].update!(quantity: 20)
    }.to change { WebhookDelivery.where(event: "stock.updated").count }.by(1)
  end
end
