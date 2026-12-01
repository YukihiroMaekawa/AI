# frozen_string_literal: true

require "rails_helper"

RSpec.describe BoxPackingJob do
  it "packs allocated orders and records per-order results on the batch" do
    order = create_order_with_line(
      order_number: "ORD-JOB-801", product: products(:one), quantity: 3,
      recipient_name: "一括太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 2,
      input: { order_ids: [ order.id, orders(:ord_001).id ] } # ord_001 は未引当なので対象外
    )

    BoxPackingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(order.reload.status).to eq("packed")
    expect(order.shipment_boxes.count).to eq(1)
  end

  it "when no order can be packed the empty packing run is removed" do
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 1,
      input: { order_ids: [ orders(:ord_001).id ] } # ord_001 は未引当なので対象外
    )

    # 箱が1つもできなかった箱割り番号は残らない（実行前後で件数が変わらない）
    expect {
      BoxPackingJob.perform_now(batch.id)
    }.not_to change { PackingRun.count }

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(0)
    expect(batch.failure_count).to eq(0)
    expect(batch.details).to eq([])
    expect(orders(:ord_001).reload.status).to eq("pending")
  end

  it "removes the empty packing run even when the job fails with an unexpected error" do
    order = create_order_with_line(
      order_number: "ORD-JOB-804", product: products(:one), quantity: 3,
      recipient_name: "一括太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 1,
      input: { order_ids: [ order.id ] }
    )
    # 想定外の例外（rescue 対象でないエラー）で箱割りが落ちる状況を再現する
    allow_any_instance_of(BoxPacker).to receive(:pack!).and_raise(RuntimeError, "想定外のエラー")

    expect {
      expect {
        BoxPackingJob.perform_now(batch.id)
      }.to raise_error(RuntimeError, "想定外のエラー")
    }.not_to change { PackingRun.count }

    expect(batch.reload.status).to eq("failed")
    expect(order.reload.status).to eq("allocated")
  end

  it "all orders in one bulk run share a single packing run" do
    orders = %w[ORD-JOB-802 ORD-JOB-803].map do |number|
      order = create_order_with_line(
        order_number: number, product: products(:one), quantity: 2,
        recipient_name: "一括太郎", recipient_address: "東京都",
        delivery_date: Date.new(2026, 12, 24), status: "pending"
      )
      OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
      order
    end
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 2,
      input: { order_ids: orders.map(&:id) }
    )

    expect {
      BoxPackingJob.perform_now(batch.id)
    }.to change { PackingRun.count }.by(1)

    runs = orders.flat_map { |o| o.reload.shipment_boxes.map(&:packing_run) }.uniq
    expect(runs.size).to eq(1)
    expect(runs.first.orders_count).to eq(2)
  end
end
