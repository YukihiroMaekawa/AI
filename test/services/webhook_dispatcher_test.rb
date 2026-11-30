# frozen_string_literal: true

require "test_helper"

class WebhookDispatcherTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  # アプリのキューアダプタは GoodJob のため、enqueue の検証には
  # テストアダプタへ切り替える（終わったら戻す）
  setup do
    @original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  teardown do
    ActiveJob::Base.queue_adapter = @original_adapter
  end

  def create_webhook(events:, enabled: true, name: "配送先")
    Webhook.create!(name: name, url: "https://example.com/hook", events: events, enabled: enabled)
  end

  test "creates a delivery and enqueues a job for each subscribed enabled webhook" do
    webhook = create_webhook(events: %w[product.created])
    create_webhook(events: %w[product.created], name: "配送先2")

    assert_difference "WebhookDelivery.count", 2 do
      assert_enqueued_jobs 2, only: WebhookDeliveryJob do
        WebhookDispatcher.dispatch(event: "product.created", data: { "code" => "SKU-1" },
                                   subject_label: "商品 SKU-1")
      end
    end

    delivery = webhook.webhook_deliveries.sole
    assert_equal "product.created", delivery.event
    assert_equal "pending", delivery.status
    assert_equal "商品 SKU-1", delivery.subject_label
    assert_equal "product.created", delivery.payload["event"]
    assert_equal({ "code" => "SKU-1" }, delivery.payload["data"])
    assert delivery.payload["occurred_at"].present?
  end

  test "does not create deliveries for unsubscribed or disabled webhooks" do
    create_webhook(events: %w[order.created])
    create_webhook(events: %w[product.created], enabled: false, name: "無効な配送先")

    assert_no_difference "WebhookDelivery.count" do
      assert_no_enqueued_jobs only: WebhookDeliveryJob do
        WebhookDispatcher.dispatch(event: "product.created", data: {})
      end
    end
  end

  test "does nothing when no webhook exists" do
    assert_no_difference "WebhookDelivery.count" do
      WebhookDispatcher.dispatch(event: "product.created", data: {})
    end
  end

  test "model callbacks fire CRUD events for masters" do
    create_webhook(events: %w[product.created product.updated product.deleted])

    product = nil
    assert_difference "WebhookDelivery.count", 1 do
      product = Product.create!(code: "WHD-001", name: "発火商品", category: "テスト",
                                weight_grams: 100, packing_type: "small")
    end
    delivery = WebhookDelivery.last
    assert_equal "product.created", delivery.event
    assert_equal "WHD-001", delivery.payload.dig("data", "code")

    assert_difference "WebhookDelivery.count", 1 do
      product.update!(name: "発火商品（更新）")
    end
    assert_equal "product.updated", WebhookDelivery.last.event
    assert_equal "発火商品（更新）", WebhookDelivery.last.payload.dig("data", "name")

    assert_difference "WebhookDelivery.count", 1 do
      product.destroy!
    end
    delivery = WebhookDelivery.last
    assert_equal "product.deleted", delivery.event
    # 削除イベントの data は削除直前の表現
    assert_equal "WHD-001", delivery.payload.dig("data", "code")
  end

  test "order cancel via status change fires order.cancelled, not order.updated" do
    create_webhook(events: %w[order.created order.updated order.cancelled])
    product = Product.create!(code: "WHD-002", name: "発火商品2", category: "テスト",
                              weight_grams: 100, packing_type: "small")
    order = create_order_with_line(order_number: "WHD-ORD-001", product: product, quantity: 1)
    assert_equal "order.created", WebhookDelivery.last.event

    assert_difference "WebhookDelivery.count", 1 do
      order.update!(status: "cancelled")
    end
    assert_equal "order.cancelled", WebhookDelivery.last.event
  end

  test "order content update fires order.updated but status-only transition does not" do
    create_webhook(events: %w[order.updated])
    product = Product.create!(code: "WHD-003", name: "発火商品3", category: "テスト",
                              weight_grams: 100, packing_type: "small")
    order = create_order_with_line(order_number: "WHD-ORD-002", product: product, quantity: 1)

    assert_difference "WebhookDelivery.count", 1 do
      order.update!(recipient_name: "変更後太郎")
    end

    # 明細だけの変更（update_with_lines）でも発火する
    assert_difference "WebhookDelivery.count", 1 do
      order.update_with_lines({}, [ { product_id: product.id, quantity: 5 } ])
    end
    assert_equal 5, WebhookDelivery.last.payload.dig("data", "lines", 0, "quantity")

    assert_no_difference "WebhookDelivery.count" do
      order.update!(status: "allocated")
    end
  end

  test "packing, slip export, inspection and shipment fire their business events" do
    create_webhook(events: %w[packing.completed slip_export.completed
                              inspection.completed shipment.completed])
    stocked = create_stocked_product(code: "WHD-005", quantity: 10)
    order = create_order_with_line(order_number: "WHD-ORD-004", product: stocked[:product], quantity: 2)
    OrderAllocator.new(order, warehouse: stocked[:warehouse]).allocate!

    assert_difference "WebhookDelivery.where(event: 'packing.completed').count", 1 do
      BoxPacker.new(order.reload).pack!
    end
    packing_delivery = WebhookDelivery.find_by!(event: "packing.completed")
    assert packing_delivery.payload.dig("data", "packing_run_id").present?
    slip_number = packing_delivery.payload.dig("data", "boxes", 0, "slip_number")
    assert slip_number.present?

    box = order.reload.shipment_boxes.sole
    run = box.packing_run
    Dir.mktmpdir do |dir|
      assert_difference "WebhookDelivery.where(event: 'slip_export.completed').count", 1 do
        SlipExporter.new(run, root_dir: dir).export!
      end
    end
    export_delivery = WebhookDelivery.find_by!(event: "slip_export.completed")
    assert_equal run.id, export_delivery.payload.dig("data", "packing_run_id")

    allocation = order.allocations.sole
    assert_difference "WebhookDelivery.where(event: 'inspection.completed').count", 1 do
      result = InspectionVerifier.new(box).verify(allocation.qr_payload, stocked[:shelf].qr_payload)
      assert_equal "ok", result[:result]
    end
    inspection_delivery = WebhookDelivery.find_by!(event: "inspection.completed")
    assert_equal slip_number, inspection_delivery.payload.dig("data", "slip_number")

    assert_difference "WebhookDelivery.where(event: 'shipment.completed').count", 1 do
      BoxShipper.new(box.reload).ship!
    end
    shipment_delivery = WebhookDelivery.find_by!(event: "shipment.completed")
    assert_equal slip_number, shipment_delivery.payload.dig("data", "slip_number")
    assert_equal "shipped", shipment_delivery.payload.dig("data", "status")
  end

  test "stock internal updates from allocation do not fire stock.updated" do
    create_webhook(events: %w[stock.created stock.updated allocation.created])
    stocked = create_stocked_product(code: "WHD-004", quantity: 10)
    assert_equal "stock.created", WebhookDelivery.last.event

    order = create_order_with_line(order_number: "WHD-ORD-003", product: stocked[:product], quantity: 3)
    assert_difference "WebhookDelivery.where(event: 'allocation.created').count", 1 do
      assert_no_difference "WebhookDelivery.where(event: 'stock.updated').count" do
        OrderAllocator.new(order, warehouse: stocked[:warehouse]).allocate!
      end
    end

    # 在庫そのものの編集（数量変更）は発火する
    assert_difference "WebhookDelivery.where(event: 'stock.updated').count", 1 do
      stocked[:stock].update!(quantity: 20)
    end
  end
end
