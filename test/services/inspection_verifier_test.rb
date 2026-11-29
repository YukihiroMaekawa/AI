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

  test "valid code returns ok and marks the allocation inspected" do
    order = allocated_order
    alloc = order.allocations.first
    result = InspectionVerifier.new(packed_box(order)).verify(alloc.qr_payload)
    assert_equal "ok", result[:result]
    assert_equal alloc.id, result[:allocation_id]
    assert alloc.reload.inspected_at.present?
  end

  test "malformed code is rejected" do
    order = allocated_order
    result = InspectionVerifier.new(packed_box(order)).verify("GARBAGE")
    assert_equal "ng", result[:result]
    assert_match "形式", result[:message]
  end

  test "code from another order is rejected" do
    order = allocated_order
    other = create_order_with_line(
      order_number: "ORD-SVC-002", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    OrderAllocator.new(other, warehouse: warehouses(:main)).allocate!
    result = InspectionVerifier.new(packed_box(order)).verify(other.allocations.first.qr_payload)
    assert_equal "ng", result[:result]
    assert_match "別の注文", result[:message]
  end

  test "tampered shelf code is rejected without marking inspected" do
    order = allocated_order
    alloc = order.allocations.first
    tampered = alloc.qr_payload.sub("A001", "A999")
    result = InspectionVerifier.new(packed_box(order)).verify(tampered)
    assert_equal "ng", result[:result]
    assert_nil alloc.reload.inspected_at
  end

  test "unknown allocation id is rejected" do
    order = allocated_order
    code = order.allocations.first.qr_payload.sub(/:\d+\z/, ":999999")
    result = InspectionVerifier.new(packed_box(order)).verify(code)
    assert_equal "ng", result[:result]
    assert_match "引当明細にない", result[:message]
  end

  test "rescanning keeps the original inspected_at" do
    order = allocated_order
    alloc = order.allocations.first
    verifier = InspectionVerifier.new(packed_box(order))
    verifier.verify(alloc.qr_payload)
    first = alloc.reload.inspected_at
    result = verifier.verify(alloc.qr_payload)
    assert_equal "ok", result[:result]
    assert_equal first.to_i, alloc.reload.inspected_at.to_i
  end
end
