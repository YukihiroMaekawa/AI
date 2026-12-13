# frozen_string_literal: true

require "rails_helper"

# Webhook ペイロード（data 部と対象ラベル）の組み立て規則。
# イベント発生前の状態（未出力・未検品など）では該当項目が nil になることを担保する。
RSpec.describe Webhooks::Payload do
  it "subject_label is nil for an unsupported subject" do
    expect(Webhooks::Payload.subject_label(BatchRun.new)).to be_nil
  end

  it "data_for is nil for an unsupported subject" do
    expect(Webhooks::Payload.data_for("batch.completed", BatchRun.new)).to be_nil
  end

  it "supplier data uses the API supplier representation and label" do
    data = Webhooks::Payload.data_for("supplier.created", suppliers(:sup_one))
    expect(data[:code]).to eq("SUP-001")
    expect(data[:name]).to eq("仕入先A")
    expect(Webhooks::Payload.subject_label(suppliers(:sup_one))).to eq("仕入先 SUP-001")
  end

  it "customer data uses the API customer representation and label" do
    data = Webhooks::Payload.data_for("customer.created", customers(:cus_one))
    expect(data[:code]).to eq("CUS-001")
    expect(data[:point_balance]).to eq(91)
    expect(Webhooks::Payload.subject_label(customers(:cus_one))).to eq("顧客 CUS-001")
  end

  it "inbound schedule data uses the API representation with lines and label" do
    data = Webhooks::Payload.data_for("inbound_schedule.created", inbound_schedules(:inb_001))
    expect(data[:schedule_number]).to eq("INB-2026-001")
    expect(data[:status]).to eq("pending")
    expect(data[:supplier_code]).to eq("SUP-001")
    expect(data[:warehouse_code]).to eq("MAIN")
    expect(data[:lines].map { |l| l[:product_code] }).to match_array(%w[SKU-001 SKU-002])
    expect(Webhooks::Payload.subject_label(inbound_schedules(:inb_001))).to eq("入庫予定 INB-2026-001")
  end

  it "packing.completed without a packing run has a nil packing_run_id" do
    order = create_order_with_line(
      order_number: "ORD-WP-001", product: products(:one), quantity: 2,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call

    data = Webhooks::Payload.data_for("packing.completed", order.reload)
    expect(data[:packing_run_id]).to be_nil
    expect(data[:boxes].size).to eq(1)
  end

  it "slip export data has a nil exported_at before export" do
    run = PackingRun.create!

    data = Webhooks::Payload.data_for("slip_export.completed", run)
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
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    allocation = order.allocations.first

    data = Webhooks::Payload.data_for("inspection.completed", allocation)
    expect(data[:order_number]).to eq("ORD-WP-002")
    expect(data[:slip_number]).to be_nil
    expect(data[:inspected_at]).to be_nil
    expect(data[:product_code]).to eq("SKU-001")
    expect(data[:quantity]).to eq(2)
  end
end
