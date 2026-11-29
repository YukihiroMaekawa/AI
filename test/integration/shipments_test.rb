# frozen_string_literal: true

require "test_helper"

class ShipmentsIntegrationTest < ActionDispatch::IntegrationTest
  def allocated_order(inspect: true)
    order = create_order_with_line(
      order_number: "ORD-SHIP-001", product: products(:one), quantity: 25,
      recipient_name: "出庫太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.allocations.update_all(inspected_at: Time.current) if inspect
    order.reload
  end

  test "shipping decrements stocks, removes allocations and marks the order shipped" do
    order = allocated_order
    stock1 = stocks(:a_001) # 10
    stock2 = stocks(:a_002) # 20

    post ship_order_path(order)
    assert_redirected_to shipments_path

    assert_equal "shipped", order.reload.status
    assert_equal 0, order.allocations.count
    assert_equal 0, stock1.reload.quantity
    assert_equal 5, stock2.reload.quantity
  end

  test "shipping is blocked until inspection is complete" do
    order = allocated_order(inspect: false)
    assert_no_changes -> { stocks(:a_001).reload.quantity } do
      post ship_order_path(order)
    end
    assert_equal "allocated", order.reload.status
    assert order.allocations.exists?
  end

  test "shipper raises when stock was reduced after allocation" do
    order = allocated_order
    # 画面からは引当済み未満に下げられないため、不整合データの再現に update_columns を使う
    stocks(:a_001).update_columns(quantity: 3)
    assert_raises(OrderShipper::InsufficientStock) { OrderShipper.new(order).ship! }
    assert_equal "allocated", order.reload.status
  end

  test "shipments index lists waiting orders and the confirm page shows stock before and after" do
    order = allocated_order
    get shipments_path
    assert_response :success
    assert_match '"component":"shipments/index"', response.body
    assert_match "ORD-SHIP-001", response.body

    get shipment_order_path(order)
    assert_response :success
    assert_match '"component":"orders/shipment"', response.body
  end

  test "shipment page is not available for a pending order" do
    get shipment_order_path(orders(:ord_001))
    assert_redirected_to shipments_path
  end
end
