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

  def check_params(allocation)
    { slip_code: allocation.qr_payload, shelf_code: allocation.stock.shelf.qr_payload }
  end

  test "scanning matching slip and shelf QRs marks the line inspected and completes when all done" do
    order = packed_order
    box = order.shipment_boxes.first
    allocations = box.allocations.order(:id)
    assert_equal 2, allocations.count

    post inspection_check_shipment_box_path(box), params: check_params(allocations.first), as: :json
    body = JSON.parse(response.body)
    assert_equal "ok", body["result"]
    assert allocations.first.reload.inspected_at.present?
    assert_equal false, body["inspection"]["completed"]

    post inspection_check_shipment_box_path(box), params: check_params(allocations.last), as: :json
    body = JSON.parse(response.body)
    assert_equal "ok", body["result"]
    assert_equal true, body["inspection"]["completed"]
  end

  test "slip QR from another order is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    other = create_order_with_line(
      order_number: "ORD-CHK-002", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    OrderAllocator.new(other, warehouse: warehouses(:main)).allocate!
    foreign_alloc = other.allocations.first

    post inspection_check_shipment_box_path(box), params: check_params(foreign_alloc), as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
    assert_match "別の注文", body["message"]
    assert order.allocations.reload.all? { |a| a.inspected_at.nil? }
  end

  test "shelf QR of a different shelf is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    alloc = box.allocations.first
    other_shelf = (Shelf.where(location: locations(:a001)) - [ alloc.stock.shelf ]).first

    post inspection_check_shipment_box_path(box),
         params: { slip_code: alloc.qr_payload, shelf_code: other_shelf.qr_payload }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
    assert_match "棚が一致しません", body["message"]
    assert_nil alloc.reload.inspected_at
  end

  test "tampered slip location code is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    alloc = box.allocations.first
    code = alloc.qr_payload.sub("A001", "A999")
    post inspection_check_shipment_box_path(box),
         params: { slip_code: code, shelf_code: alloc.stock.shelf.qr_payload }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
  end

  test "malformed codes are rejected and rescanning an inspected line stays ok" do
    order = packed_order
    box = order.shipment_boxes.first
    post inspection_check_shipment_box_path(box),
         params: { slip_code: "GARBAGE", shelf_code: "GARBAGE" }, as: :json
    assert_equal "ng", JSON.parse(response.body)["result"]

    alloc = box.allocations.first
    post inspection_check_shipment_box_path(box), params: check_params(alloc), as: :json
    assert_equal "ok", JSON.parse(response.body)["result"]
    first_time = alloc.reload.inspected_at
    post inspection_check_shipment_box_path(box), params: check_params(alloc), as: :json
    assert_equal "ok", JSON.parse(response.body)["result"]
    assert_equal first_time.to_i, alloc.reload.inspected_at.to_i
  end

  test "lookup returns the target line for a slip QR without marking it inspected" do
    order = packed_order
    box = order.shipment_boxes.first
    alloc = box.allocations.order(:id).first

    post inspection_lookup_shipment_box_path(box), params: { slip_code: alloc.qr_payload }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ok", body["result"]
    assert_equal alloc.id, body["line"]["allocation_id"]
    assert_equal alloc.stock.product.code, body["line"]["product_code"]
    assert_nil alloc.reload.inspected_at
  end

  test "lookup rejects a slip QR from another order and a malformed code" do
    order = packed_order
    box = order.shipment_boxes.first
    other = create_order_with_line(
      order_number: "ORD-CHK-003", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    OrderAllocator.new(other, warehouse: warehouses(:main)).allocate!

    post inspection_lookup_shipment_box_path(box),
         params: { slip_code: other.allocations.first.qr_payload }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
    assert_nil body["line"]

    post inspection_lookup_shipment_box_path(box), params: { slip_code: "GARBAGE" }, as: :json
    body = JSON.parse(response.body)
    assert_equal "ng", body["result"]
    assert_nil body["line"]
  end

  test "inspection page requires a packed order" do
    order = orders(:ord_001) # pending
    box = order.shipment_boxes.create!(sequence: 1, delivery_type: "normal",
                                       slip_number: "DSP-TEST-01", status: "packed",
                                       packing_run: PackingRun.create!)
    get inspection_shipment_box_path(box)
    assert_redirected_to packings_path
    follow_redirect!
    assert_match "検品は箱割り済みの注文のみ可能です", response.body
  end
end
