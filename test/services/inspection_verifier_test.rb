# frozen_string_literal: true

require "test_helper"

class InspectionVerifierTest < ActiveSupport::TestCase
  def allocated_order
    order = create_order_with_line(
      order_number: "ORD-SVC-001", product: products(:one), quantity: 25,
      recipient_name: "検品太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.reload
  end

  def packed_box(order)
    order.shipment_boxes.first
  end

  def shelf_payload_for(allocation)
    allocation.stock.shelf.qr_payload
  end

  test "valid slip and shelf codes return ok and mark the allocation inspected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload, shelf_payload_for(alloc))
    assert_equal "ok", result[:result]
    assert_equal alloc.id, result[:allocation_id]
    assert alloc.reload.inspected_at.present?
  end

  test "malformed slip code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify("GARBAGE", shelf_payload_for(alloc))
    assert_equal "ng", result[:result]
    assert_match "伝票QRコードの形式", result[:message]
  end

  test "malformed shelf code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload, "GARBAGE")
    assert_equal "ng", result[:result]
    assert_match "棚QRコードの形式", result[:message]
    assert_nil alloc.reload.inspected_at
  end

  test "slip code from another order is rejected" do
    order = allocated_order
    other = create_order_with_line(
      order_number: "ORD-SVC-002", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    OrderAllocator.new(other, warehouse: warehouses(:main)).allocate!
    other_alloc = other.allocations.first
    result = InspectionVerifier.new(packed_box(order))
             .verify(other_alloc.qr_payload, shelf_payload_for(other_alloc))
    assert_equal "ng", result[:result]
    assert_match "別の注文", result[:message]
  end

  test "tampered slip shelf code is rejected without marking inspected" do
    order = allocated_order
    alloc = order.allocations.first
    tampered = alloc.qr_payload.sub("A001", "A999")
    result = InspectionVerifier.new(packed_box(order)).verify(tampered, shelf_payload_for(alloc))
    assert_equal "ng", result[:result]
    assert_nil alloc.reload.inspected_at
  end

  test "unknown allocation id is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    code = alloc.qr_payload.sub(/:\d+\z/, ":999999")
    result = InspectionVerifier.new(packed_box(order)).verify(code, shelf_payload_for(alloc))
    assert_equal "ng", result[:result]
    assert_match "引当明細にない", result[:message]
  end

  test "shelf code of a different shelf is rejected as a shelf mismatch" do
    order = allocated_order
    alloc = order.allocations.first
    other_shelf = (Shelf.where(location: locations(:a001)) - [ alloc.stock.shelf ]).first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload, other_shelf.qr_payload)
    assert_equal "ng", result[:result]
    assert_match "棚が一致しません", result[:message]
    assert_nil alloc.reload.inspected_at
  end

  test "shelf code for a nonexistent shelf is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload, "SHELF1:MAIN:A001:999")
    assert_equal "ng", result[:result]
    assert_match "棚が見つかりません", result[:message]
    assert_nil alloc.reload.inspected_at
  end

  test "shelf code with an unknown warehouse code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload, "SHELF1:NOPE:A001:001")
    assert_equal "ng", result[:result]
    assert_match "棚が見つかりません", result[:message]
    assert_nil alloc.reload.inspected_at
  end

  test "shelf code with an unknown location code is rejected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload, "SHELF1:MAIN:Z999:001")
    assert_equal "ng", result[:result]
    assert_match "棚が見つかりません", result[:message]
    assert_nil alloc.reload.inspected_at
  end

  test "rescanning keeps the original inspected_at" do
    order = allocated_order
    alloc = order.allocations.first
    verifier = InspectionVerifier.new(packed_box(order))
    verifier.verify(alloc.qr_payload, shelf_payload_for(alloc))
    first = alloc.reload.inspected_at
    result = verifier.verify(alloc.qr_payload, shelf_payload_for(alloc))
    assert_equal "ok", result[:result]
    assert_equal first.to_i, alloc.reload.inspected_at.to_i
  end

  test "lookup identifies the allocation from a slip code without recording inspection" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).lookup(alloc.qr_payload)
    assert_equal "ok", result[:result]
    assert_equal alloc.id, result[:allocation_id]
    assert_nil alloc.reload.inspected_at
  end

  test "lookup rejects a malformed slip code" do
    order = allocated_order
    result = InspectionVerifier.new(packed_box(order)).lookup("GARBAGE")
    assert_equal "ng", result[:result]
    assert_match "伝票QRコードの形式", result[:message]
  end

  test "lookup rejects a slip code from another order" do
    order = allocated_order
    other = create_order_with_line(
      order_number: "ORD-SVC-003", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    OrderAllocator.new(other, warehouse: warehouses(:main)).allocate!
    result = InspectionVerifier.new(packed_box(order)).lookup(other.allocations.first.qr_payload)
    assert_equal "ng", result[:result]
    assert_match "別の注文", result[:message]
  end
end
