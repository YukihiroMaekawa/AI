# frozen_string_literal: true

require "test_helper"

class InspectionsIntegrationTest < ActionDispatch::IntegrationTest
  def packed_order
    order = create_order_with_line(
      order_number: "ORD-CHK-001", product: products(:one), quantity: 25,
      recipient_name: "検品太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.reload
  end

  test "scanning a matching QR marks the line inspected and completes when all done" do
    order = packed_order
    box = order.shipment_boxes.first
    allocations = box.allocations.order(:id)
    assert_equal 2, allocations.count

    post inspection_check_shipment_box_path(box), params: { code: allocations.first.qr_payload }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ok", body["result"]
    assert allocations.first.reload.inspected_at.present?
    assert_equal false, body["inspection"]["completed"]

    post inspection_check_shipment_box_path(box), params: { code: allocations.last.qr_payload }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ok", body["result"]
    assert_equal true, body["inspection"]["completed"]
  end

  test "QR from another order is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    other = create_order_with_line(
      order_number: "ORD-CHK-002", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    OrderAllocator.new(other, warehouse: warehouses(:main)).allocate!
    foreign_code = other.allocations.first.qr_payload

    post inspection_check_shipment_box_path(box), params: { code: foreign_code }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
    assert_match "別の注文", body["message"]
    assert order.allocations.reload.all? { |a| a.inspected_at.nil? }
  end

  test "tampered location code is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    code = box.allocations.first.qr_payload.sub("A001", "A999")
    post inspection_check_shipment_box_path(box), params: { code: code }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
  end

  test "malformed code is rejected and rescanning an inspected line stays ok" do
    order = packed_order
    box = order.shipment_boxes.first
    post inspection_check_shipment_box_path(box), params: { code: "GARBAGE" }, as: :json
    assert_equal "ng", JSON.parse(response.body)["result"]

    alloc = box.allocations.first
    post inspection_check_shipment_box_path(box), params: { code: alloc.qr_payload }, as: :json
    assert_equal "ok", JSON.parse(response.body)["result"]
    first_time = alloc.reload.inspected_at
    post inspection_check_shipment_box_path(box), params: { code: alloc.qr_payload }, as: :json
    assert_equal "ok", JSON.parse(response.body)["result"]
    assert_equal first_time.to_i, alloc.reload.inspected_at.to_i
  end

  test "inspection page requires a packed order" do
    order = orders(:ord_001) # pending
    box = order.shipment_boxes.create!(sequence: 1, delivery_type: "normal",
                                       slip_number: "DSP-TEST-01", status: "packed",
                                       packing_run: PackingRun.create!)
    get inspection_shipment_box_path(box)
    assert_redirected_to packings_path
  end
end
