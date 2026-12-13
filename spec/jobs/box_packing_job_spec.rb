# frozen_string_literal: true

require "rails_helper"

RSpec.describe BoxPackingJob do
  it "packs allocated orders and records per-order results on the batch" do
    order = create_order_with_line(
      order_number: "ORD-JOB-801", product: products(:one), quantity: 3,
      recipient_name: "一括太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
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
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 1,
      input: { order_ids: [ order.id ] }
    )
    # 想定外の例外（rescue 対象でないエラー）で箱割りが落ちる状況を再現する。
    # 箱割り自体は Shipping::BoxPacker のspecで担保済みなので、注入したダブルで失敗させる
    packer = instance_double(Shipping::BoxPacker)
    allow(packer).to receive(:call).and_raise(RuntimeError, "想定外のエラー")
    packer_class = class_double(Shipping::BoxPacker)
    allow(packer_class).to receive(:new).and_return(packer)
    allow(BoxPackingJob).to receive(:packer_class).and_return(packer_class)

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
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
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

  it "packs only allocated orders when other statuses are mixed in" do
    allocated = create_allocated_order(
      order_number: "ORD-JOB-805", product: products(:one), quantity: 2,
      recipient_name: "引当済み太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24)
    )
    packed = create_packed_order(
      order_number: "ORD-JOB-806", product: products(:one), quantity: 2,
      recipient_name: "箱割り済み太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24)
    )
    # ord_001 は未引当（pending）、ord_002 は出荷済み（shipped）
    ids = [ allocated.id, orders(:ord_001).id, packed.id, orders(:ord_002).id ]
    batch = BatchRun.create!(
      kind: "box_packing", total_count: ids.size,
      input: { order_ids: ids }
    )

    BoxPackingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(0)
    # 対象外（allocated 以外）は失敗にも数えず、details にも入らない
    expect(batch.details).to eq([
      { "label" => "ORD-JOB-805", "ok" => true, "reason" => "1箱に分割" }
    ])
    expect(allocated.reload.status).to eq("packed")
    expect(allocated.shipment_boxes.count).to eq(1)
    expect(orders(:ord_001).reload.status).to eq("pending")
    expect(packed.reload.status).to eq("packed")
    expect(packed.shipment_boxes.count).to eq(1)
    expect(orders(:ord_002).reload.status).to eq("shipped")
  end

  it "records every order of a failed group as failure and still completes" do
    # 同一出荷先の2注文はまとめ出荷の1グループになる
    failing = %w[ORD-JOB-807 ORD-JOB-808].map do |number|
      create_allocated_order(
        order_number: number, product: products(:one), quantity: 2,
        recipient_name: "失敗グループ太郎", recipient_address: "東京都",
        delivery_date: Date.new(2026, 12, 24)
      )
    end
    succeeding = create_allocated_order(
      order_number: "ORD-JOB-809", product: products(:one), quantity: 2,
      recipient_name: "成功グループ花子", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 24)
    )
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 3,
      input: { order_ids: (failing + [ succeeding ]).map(&:id) }
    )
    # 失敗グループの注文を含むグループだけ InvalidStatus を上げるダブルを注入し、
    # 他グループは元の実装で箱割りさせる
    failing_numbers = failing.map(&:order_number)
    packer_class = class_double(Shipping::BoxPacker)
    allow(packer_class).to receive(:new) do |group|
      if (group.map(&:order_number) & failing_numbers).any?
        failing_packer = instance_double(Shipping::BoxPacker)
        allow(failing_packer).to receive(:call)
          .and_raise(Shipping::BoxPacker::InvalidStatus, "引当済みの注文のみ箱割りできます")
        failing_packer
      else
        Shipping::BoxPacker.new(group)
      end
    end
    allow(BoxPackingJob).to receive(:packer_class).and_return(packer_class)

    expect {
      BoxPackingJob.perform_now(batch.id)
    }.to change { PackingRun.count }.by(1)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(2)
    expect(batch.details).to eq([
      { "label" => "ORD-JOB-807", "ok" => false,
        "reason" => "引当済みの注文のみ箱割りできます" },
      { "label" => "ORD-JOB-808", "ok" => false,
        "reason" => "引当済みの注文のみ箱割りできます" },
      { "label" => "ORD-JOB-809", "ok" => true, "reason" => "1箱に分割" }
    ])
    failing.each do |order|
      expect(order.reload.status).to eq("allocated")
      expect(order.shipment_boxes.count).to eq(0)
    end
    expect(succeeding.reload.status).to eq("packed")
    expect(succeeding.shipment_boxes.count).to eq(1)
  end

  # 委譲検証: ジョブはグループ化と結果集計だけを行い、箱割りは Shipping::BoxPacker へ委譲する
  it "delegates packing to Shipping::BoxPacker with the group and the shared packing run" do
    order = create_allocated_order(
      order_number: "ORD-JOB-810", product: products(:one), quantity: 2,
      recipient_name: "委譲太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24)
    )
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 1, input: { order_ids: [ order.id ] }
    )
    packer = instance_double(Shipping::BoxPacker)
    allow(packer).to receive(:call).and_return(true)
    packer_class = class_double(Shipping::BoxPacker)
    allow(packer_class).to receive(:new).and_return(packer)
    allow(BoxPackingJob).to receive(:packer_class).and_return(packer_class)

    BoxPackingJob.perform_now(batch.id)

    expect(packer_class).to have_received(:new).with([ order ])
    expect(packer).to have_received(:call).with(packing_run: an_instance_of(PackingRun))
    expect(batch.reload.status).to eq("completed")
    expect(batch.success_count).to eq(1)
  end
end
