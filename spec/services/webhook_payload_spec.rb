# frozen_string_literal: true

require "rails_helper"

# Webhook ペイロード（data 部と対象ラベル）の組み立て規則。
# イベント発生前の状態（未出力・未検品など）では該当項目が nil になることを担保する。
RSpec.describe WebhookPayload do
  it "subject_label is nil for an unsupported subject" do
    expect(WebhookPayload.subject_label(BatchRun.new)).to be_nil
  end

  it "data_for is nil for an unsupported subject" do
    expect(WebhookPayload.data_for("batch.completed", BatchRun.new)).to be_nil
  end

  it "packing.completed without a packing run has a nil packing_run_id" do
    order = create_order_with_line(
      order_number: "ORD-WP-001", product: products(:one), quantity: 2,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!

    data = WebhookPayload.data_for("packing.completed", order.reload)
    expect(data[:packing_run_id]).to be_nil
    expect(data[:boxes].size).to eq(1)
  end

  it "slip export data has a nil exported_at before export" do
    run = PackingRun.create!

    data = WebhookPayload.data_for("slip_export.completed", run)
    expect(data[:packing_run_id]).to eq(run.id)
    expect(data[:exported_at]).to be_nil
    expect(data[:boxes]).to eq([])
  end

  it "inspection data has nil slip number and inspected_at before packing and inspection" do
    order = create_order_with_line(
      order_number: "ORD-WP-002", product: products(:one), quantity: 2,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    allocation = order.allocations.first

    data = WebhookPayload.data_for("inspection.completed", allocation)
    expect(data[:order_number]).to eq("ORD-WP-002")
    expect(data[:slip_number]).to be_nil
    expect(data[:inspected_at]).to be_nil
    expect(data[:product_code]).to eq("SKU-001")
    expect(data[:quantity]).to eq(2)
  end
end
