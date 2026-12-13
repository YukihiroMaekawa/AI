# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shipping::InspectionVerifier do
  def allocated_order
    order = create_order_with_line(
      order_number: "ORD-SVC-001", product: products(:one), quantity: 25,
      recipient_name: "検品太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload
  end

  def packed_box(order)
    order.shipment_boxes.first
  end

  def shelf_payload_for(allocation)
    allocation.stock.shelf.qr_payload
  end

  it "valid slip and shelf codes return ok and mark the allocation inspected" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(alloc.qr_payload, shelf_payload_for(alloc))
    expect(result[:result]).to eq("ok")
    expect(result[:allocation_id]).to eq(alloc.id)
    expect(alloc.reload.inspected_at).to be_present
  end

  it "malformed slip code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call("GARBAGE", shelf_payload_for(alloc))
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("伝票QRコードの形式")
  end

  it "malformed shelf code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(alloc.qr_payload, "GARBAGE")
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("棚QRコードの形式")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "slip code from another order is rejected" do
    order = allocated_order
    other = create_order_with_line(
      order_number: "ORD-SVC-002", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(other, warehouse: warehouses(:main)).call
    other_alloc = other.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order))
             .call(other_alloc.qr_payload, shelf_payload_for(other_alloc))
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("別の注文")
  end

  it "tampered slip shelf code is rejected without marking inspected" do
    order = allocated_order
    alloc = order.allocations.first
    tampered = alloc.qr_payload.sub("A001", "A999")
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(tampered, shelf_payload_for(alloc))
    expect(result[:result]).to eq("ng")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "unknown allocation id is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    code = alloc.qr_payload.sub(/:\d+\z/, ":999999")
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(code, shelf_payload_for(alloc))
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("引当明細にない")
  end

  it "shelf code of a different shelf is rejected as a shelf mismatch" do
    order = allocated_order
    alloc = order.allocations.first
    other_shelf = (Shelf.where(location: locations(:a001)) - [ alloc.stock.shelf ]).first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(alloc.qr_payload, other_shelf.qr_payload)
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("棚が一致しません")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "shelf code for a nonexistent shelf is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(alloc.qr_payload, "SHELF1:MAIN:A001:999")
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("棚が見つかりません")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "shelf code with an unknown warehouse code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(alloc.qr_payload, "SHELF1:NOPE:A001:001")
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("棚が見つかりません")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "shelf code with an unknown location code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Verify.new(packed_box(order)).call(alloc.qr_payload, "SHELF1:MAIN:Z999:001")
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("棚が見つかりません")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "rescanning keeps the original inspected_at" do
    order = allocated_order
    alloc = order.allocations.first
    verifier = Shipping::InspectionVerifier::Verify.new(packed_box(order))
    verifier.call(alloc.qr_payload, shelf_payload_for(alloc))
    first = alloc.reload.inspected_at
    result = verifier.call(alloc.qr_payload, shelf_payload_for(alloc))
    expect(result[:result]).to eq("ok")
    expect(alloc.reload.inspected_at.to_i).to eq(first.to_i)
  end

  it "lookup identifies the allocation from a slip code without recording inspection" do
    order = allocated_order
    alloc = order.allocations.first
    result = Shipping::InspectionVerifier::Lookup.new(packed_box(order)).call(alloc.qr_payload)
    expect(result[:result]).to eq("ok")
    expect(result[:allocation_id]).to eq(alloc.id)
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "lookup rejects a malformed slip code" do
    order = allocated_order
    result = Shipping::InspectionVerifier::Lookup.new(packed_box(order)).call("GARBAGE")
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("伝票QRコードの形式")
  end

  it "lookup rejects a slip code from another order" do
    order = allocated_order
    other = create_order_with_line(
      order_number: "ORD-SVC-003", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(other, warehouse: warehouses(:main)).call
    result = Shipping::InspectionVerifier::Lookup.new(packed_box(order)).call(other.allocations.first.qr_payload)
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("別の注文")
  end
end
