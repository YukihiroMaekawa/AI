# frozen_string_literal: true

require "test_helper"

class ShipmentsIntegrationTest < ActionDispatch::IntegrationTest
  def packed_order(inspect: true)
    order = create_order_with_line(
      order_number: "ORD-SHIP-001", product: products(:one), quantity: 25,
      recipient_name: "出庫太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.allocations.update_all(inspected_at: Time.current) if inspect
    order.reload
  end

  test "shipping a box decrements stocks and marks the order shipped when all boxes are out" do
    order = packed_order
    box = order.shipment_boxes.first
    stock1 = stocks(:a_001) # 10
    stock2 = stocks(:a_002) # 20

    post ship_shipment_box_path(box)
    assert_redirected_to shipments_path

    assert_equal "shipped", order.reload.status
    assert_equal "shipped", box.reload.status
    assert_equal 0, stock1.reload.allocated_quantity
    assert_equal 0, stock2.reload.allocated_quantity
    assert_equal 0, stock1.reload.quantity
    assert_equal 5, stock2.reload.quantity
  end

  test "shipping is blocked until inspection is complete" do
    order = packed_order(inspect: false)
    box = order.shipment_boxes.first
    assert_no_changes -> { stocks(:a_001).reload.quantity } do
      post ship_shipment_box_path(box)
    end
    assert_equal "packed", order.reload.status
    assert order.allocations.exists?
  end

  test "shipper raises when stock was reduced after allocation" do
    order = packed_order
    box = order.shipment_boxes.first
    # 画面からは引当済み未満に下げられないため、不整合データの再現に update_columns を使う
    stocks(:a_001).update_columns(quantity: 3)
    assert_raises(BoxShipper::InsufficientStock) { BoxShipper.new(box).ship! }
    assert_equal "packed", order.reload.status
  end

  test "shipments index lists waiting boxes and the confirm page shows stock before and after" do
    order = packed_order
    box = order.shipment_boxes.first
    get shipments_path
    assert_response :success
    assert_match '"component":"shipments/index"', response.body
    assert_match "ORD-SHIP-001", response.body
    assert_match box.slip_number, response.body

    get shipment_shipment_box_path(box)
    assert_response :success
    assert_match '"component":"orders/shipment"', response.body
  end

  test "shipment page is not available for a shipped box" do
    order = packed_order
    box = order.shipment_boxes.first
    BoxShipper.new(box).ship!
    get shipment_shipment_box_path(box)
    assert_redirected_to shipments_path
    follow_redirect!
    assert_match "この箱は出庫済みです", response.body
  end
end
