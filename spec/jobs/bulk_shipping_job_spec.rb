# frozen_string_literal: true

require "rails_helper"

RSpec.describe BulkShippingJob do
  def packed_order(number, inspect: true, quantity: 5)
    create_packed_order(
      order_number: number, product: products(:one), quantity: quantity, inspect: inspect,
      recipient_name: "一括太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
  end

  def bulk_batch(boxes)
    BatchRun.create!(
      kind: "bulk_shipping", total_count: boxes.size,
      input: { box_ids: boxes.map(&:id) }
    )
  end

  it "ships all inspected boxes and records per-box results on the batch" do
    order1 = packed_order("ORD-BS-101")
    order2 = packed_order("ORD-BS-102")
    box1 = order1.shipment_boxes.first
    box2 = order2.shipment_boxes.first
    batch = bulk_batch([ box1, box2 ])

    BulkShippingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(0)
    expect(batch.details).to eq([
      { "label" => box1.slip_number, "ok" => true, "reason" => nil },
      { "label" => box2.slip_number, "ok" => true, "reason" => nil }
    ])
    expect(box1.reload.status).to eq("shipped")
    expect(box2.reload.status).to eq("shipped")
    expect(order1.reload.status).to eq("shipped")
    expect(order2.reload.status).to eq("shipped")
  end

  it "continues past an uninspected box and records it as a failure with the reason" do
    ok_order = packed_order("ORD-BS-103")
    ng_order = packed_order("ORD-BS-104", inspect: false)
    ok_box = ok_order.shipment_boxes.first
    ng_box = ng_order.shipment_boxes.first
    batch = bulk_batch([ ok_box, ng_box ])

    BulkShippingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(1)
    failure = batch.details.find { |d| !d["ok"] }
    expect(failure["label"]).to eq(ng_box.slip_number)
    expect(failure["reason"]).to eq("検品が完了していない明細があります")
    expect(ok_box.reload.status).to eq("shipped")
    expect(ng_box.reload.status).to eq("packed")
    expect(ng_order.reload.status).to eq("packed")
  end

  it "records a box that was already shipped before execution as out of scope" do
    order = packed_order("ORD-BS-105")
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    batch = bulk_batch([ box ])

    BulkShippingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(0)
    expect(batch.failure_count).to eq(1)
    expect(batch.details).to eq([
      { "label" => box.slip_number, "ok" => false, "reason" => "出庫済みのため対象外でした" }
    ])
  end

  it "records insufficient stock as a per-box failure and leaves the box packed" do
    order = packed_order("ORD-BS-106")
    box = order.shipment_boxes.first
    stock = box.items.first.allocation.stock
    # 引当後に廃棄などで在庫が減った状態を再現する（画面からは下げられないため直接更新）
    stock.update_columns(quantity: 0)

    batch = bulk_batch([ box ])
    BulkShippingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(0)
    expect(batch.failure_count).to eq(1)
    failure = batch.details.first
    expect(failure["label"]).to eq(box.slip_number)
    expect(failure["reason"]).to include("在庫が不足しています")
    expect(box.reload.status).to eq("packed")
    expect(order.reload.status).to eq("packed")
  end

  it "marks the order shipped only when every box of the order has been shipped" do
    stocked = create_stocked_product(code: "BS-MULTI", quantity: 10, volume_rate: 20)
    order = create_packed_order(
      order_number: "ORD-BS-107", product: stocked[:product], quantity: 6,
      warehouse: stocked[:warehouse], inspect: true,
      recipient_name: "一括太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    boxes = order.shipment_boxes.ordered.to_a
    expect(boxes.size).to eq(2)

    bulk_batch([ boxes.first ]).tap { |batch| BulkShippingJob.perform_now(batch.id) }
    expect(order.reload.status).to eq("partially_shipped")

    bulk_batch([ boxes.last ]).tap { |batch| BulkShippingJob.perform_now(batch.id) }
    expect(order.reload.status).to eq("shipped")
  end

  it "fires the shipment.completed webhook once per shipped box" do
    create_webhook(%w[shipment.completed])
    order1 = packed_order("ORD-BS-108")
    order2 = packed_order("ORD-BS-109", inspect: false)
    batch = bulk_batch([ order1.shipment_boxes.first, order2.shipment_boxes.first ])

    expect {
      BulkShippingJob.perform_now(batch.id)
    }.to change { WebhookDelivery.where(event: "shipment.completed").count }.by(1)
  end

  it "records the box changes in the audit log with the batch channel" do
    order = packed_order("ORD-BS-110")
    box = order.shipment_boxes.first
    batch = bulk_batch([ box ])

    BulkShippingJob.perform_now(batch.id)

    logs = AuditLog.where(channel: "batch", subject_type: "ShipmentBox", subject_id: box.id)
    expect(logs.exists?).to be(true)
  end

  # 委譲検証: 出庫自体は Shipping::BoxShipper のspecで担保し、ジョブは対象選定と
  # 結果集計、サービスへの委譲だけを検証する
  it "delegates shipping to Shipping::BoxShipper with the box" do
    order = packed_order("ORD-BS-111")
    box = order.shipment_boxes.first
    batch = bulk_batch([ box ])
    shipper = instance_double(Shipping::BoxShipper)
    allow(shipper).to receive(:call).and_return(true)
    shipper_class = class_double(Shipping::BoxShipper)
    allow(shipper_class).to receive(:new).and_return(shipper)
    allow(BulkShippingJob).to receive(:shipper_class).and_return(shipper_class)

    BulkShippingJob.perform_now(batch.id)

    expect(shipper_class).to have_received(:new).with(box)
    expect(shipper).to have_received(:call)
    expect(batch.reload.success_count).to eq(1)
  end

  it "records the shipper failure reason per box" do
    order = packed_order("ORD-BS-112")
    box = order.shipment_boxes.first
    batch = bulk_batch([ box ])
    shipper = instance_double(Shipping::BoxShipper)
    allow(shipper).to receive(:call)
      .and_raise(Shipping::BoxShipper::NotInspected, "検品が完了していない明細があります")
    shipper_class = class_double(Shipping::BoxShipper)
    allow(shipper_class).to receive(:new).and_return(shipper)
    allow(BulkShippingJob).to receive(:shipper_class).and_return(shipper_class)

    BulkShippingJob.perform_now(batch.id)

    batch.reload
    expect(batch.failure_count).to eq(1)
    expect(batch.details.first["reason"]).to eq("検品が完了していない明細があります")
  end
end
