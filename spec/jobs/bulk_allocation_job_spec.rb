# frozen_string_literal: true

require "rails_helper"

RSpec.describe BulkAllocationJob do
  it "allocates pending orders and records per-order results on the batch" do
    big = create_order_with_line(
      order_number: "ORD-JOB-902", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 2,
      input: { order_ids: [ orders(:ord_001).id, big.id ] }
    )

    BulkAllocationJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.total_count).to eq(2)
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(1)
    expect(batch.started_at).to be_present
    expect(batch.finished_at).to be_present
    expect(orders(:ord_001).reload.status).to eq("allocated")
    expect(big.reload.status).to eq("pending")
    failure = batch.details.find { |d| !d["ok"] }
    expect(failure["label"]).to eq("ORD-JOB-902")
    expect(failure["reason"]).to include("在庫が不足")
  end

  # 在庫（商品one: 30個）に対して2件とも20個必要なため、片方しか引当できない。
  # 選択順・登録順ではなく配送予定日の早い注文が優先されること
  it "allocates earlier delivery dates first when stock is short" do
    late = create_order_with_line(
      order_number: "ORD-JOB-910", product: products(:one), quantity: 20,
      delivery_date: Date.new(2026, 12, 25), status: "pending"
    )
    early = create_order_with_line(
      order_number: "ORD-JOB-911", product: products(:one), quantity: 20,
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 2,
      input: { order_ids: [ late.id, early.id ] }
    )

    BulkAllocationJob.perform_now(batch.id)

    expect(early.reload.status).to eq("allocated")
    expect(late.reload.status).to eq("pending")
    expect(batch.reload.success_count).to eq(1)
    expect(batch.failure_count).to eq(1)
  end

  it "allocates in registration order when delivery dates are the same" do
    first = create_order_with_line(
      order_number: "ORD-JOB-912", product: products(:one), quantity: 20,
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    second = create_order_with_line(
      order_number: "ORD-JOB-913", product: products(:one), quantity: 20,
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 2,
      input: { order_ids: [ second.id, first.id ] }
    )

    BulkAllocationJob.perform_now(batch.id)

    expect(first.reload.status).to eq("allocated")
    expect(second.reload.status).to eq("pending")
  end

  it "nonexistent orders are out of scope and the batch still completes" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1, input: { order_ids: [ 999_999 ] })
    # 対象が存在しない場合は全件対象外として完了する（例外にはならない）。
    # バッチ自体が失敗する経路は BatchJob のスペックで担保する
    BulkAllocationJob.perform_now(batch.id)
    expect(batch.reload.status).to eq("completed")
    expect(batch.success_count).to eq(0)
  end

  # 委譲検証: 引当自体は Orders::OrderAllocator::Allocate のspecで担保し、ジョブは対象選定と
  # 結果集計、サービスへの委譲（引数含む）だけを検証する
  it "delegates allocation to Orders::OrderAllocator::Allocate with the order and warehouse" do
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 1,
      input: { order_ids: [ orders(:ord_001).id ], warehouse_id: warehouses(:main).id }
    )
    allocator = instance_double(Orders::OrderAllocator::Allocate)
    allow(allocator).to receive(:call).and_return(true)
    allocator_class = class_double(Orders::OrderAllocator::Allocate)
    allow(allocator_class).to receive(:new).and_return(allocator)
    allow(BulkAllocationJob).to receive(:allocator_class).and_return(allocator_class)

    BulkAllocationJob.perform_now(batch.id)

    expect(allocator_class).to have_received(:new)
      .with(orders(:ord_001), warehouse: warehouses(:main))
    expect(allocator).to have_received(:call)
    expect(batch.reload.success_count).to eq(1)
  end

  it "records the allocator failure reason and continues" do
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 1,
      input: { order_ids: [ orders(:ord_001).id ], warehouse_id: warehouses(:main).id }
    )
    allocator = instance_double(Orders::OrderAllocator::Allocate)
    allow(allocator).to receive(:call)
      .and_raise(Orders::OrderAllocator::InsufficientStock.new(required: 5, available: 2))
    allocator_class = class_double(Orders::OrderAllocator::Allocate)
    allow(allocator_class).to receive(:new).and_return(allocator)
    allow(BulkAllocationJob).to receive(:allocator_class).and_return(allocator_class)

    BulkAllocationJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.failure_count).to eq(1)
    expect(batch.details.first["reason"]).to include("在庫が不足しています")
  end
end
