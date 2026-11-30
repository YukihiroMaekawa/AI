# frozen_string_literal: true

require "test_helper"

# Webhook ペイロード（data 部と対象ラベル）の組み立て規則。
# イベント発生前の状態（未出力・未検品など）では該当項目が nil になることを担保する。
class WebhookPayloadTest < ActiveSupport::TestCase
  test "subject_label is nil for an unsupported subject" do
    assert_nil WebhookPayload.subject_label(BatchRun.new)
  end

  test "data_for is nil for an unsupported subject" do
    assert_nil WebhookPayload.data_for("batch.completed", BatchRun.new)
  end

  test "packing.completed without a packing run has a nil packing_run_id" do
    order = create_order_with_line(
      order_number: "ORD-WP-001", product: products(:one), quantity: 2,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!

    data = WebhookPayload.data_for("packing.completed", order.reload)
    assert_nil data[:packing_run_id]
    assert_equal 1, data[:boxes].size
  end

  test "slip export data has a nil exported_at before export" do
    run = PackingRun.create!

    data = WebhookPayload.data_for("slip_export.completed", run)
    assert_equal run.id, data[:packing_run_id]
    assert_nil data[:exported_at]
    assert_equal [], data[:boxes]
  end

  test "inspection data has nil slip number and inspected_at before packing and inspection" do
    order = create_order_with_line(
      order_number: "ORD-WP-002", product: products(:one), quantity: 2,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    allocation = order.allocations.first

    data = WebhookPayload.data_for("inspection.completed", allocation)
    assert_equal "ORD-WP-002", data[:order_number]
    assert_nil data[:slip_number]
    assert_nil data[:inspected_at]
    assert_equal "SKU-001", data[:product_code]
    assert_equal 2, data[:quantity]
  end
end
