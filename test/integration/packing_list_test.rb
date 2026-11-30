# frozen_string_literal: true

require "test_helper"

# 箱割り画面（PackingListController）の一覧表示と個別箱割り・取消の統合テスト。
class PackingListIntegrationTest < ActionDispatch::IntegrationTest
  def allocated_order(number, quantity: 2)
    order = create_order_with_line(
      order_number: number, product: products(:one), quantity: quantity,
      recipient_name: "箱割り太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  test "index lists allocated orders without boxes and packed orders with boxes" do
    allocated_order("ORD-PK-001")
    packed = allocated_order("ORD-PK-002")
    BoxPacker.new(packed).pack!
    slip_number = packed.reload.shipment_boxes.first.slip_number

    get packings_path
    assert_response :success
    assert_match '"component":"packings/index"', response.body
    assert_match '"order_number":"ORD-PK-001"', response.body
    assert_match '"boxes":[]', response.body
    assert_match '"order_number":"ORD-PK-002"', response.body
    assert_match slip_number, response.body
  end

  test "pack action packs an allocated order and reports it" do
    order = allocated_order("ORD-PK-003")

    post pack_packing_path(order)
    assert_redirected_to packings_path
    assert_equal "packed", order.reload.status
    follow_redirect!
    assert_match '"packed":["ORD-PK-003"]', response.body
  end

  test "pack action reports failure for a pending order" do
    post pack_packing_path(orders(:ord_001))
    assert_redirected_to packings_path
    assert_equal "pending", orders(:ord_001).reload.status
    follow_redirect!
    assert_match '"failed":[{"order_number":"ORD-2026-001"', response.body
    assert_match "引当済みの注文のみ箱割りできます", response.body
  end

  test "unpack action returns a packed order to allocated" do
    order = allocated_order("ORD-PK-004")
    BoxPacker.new(order).pack!

    post unpack_packing_path(order)
    assert_redirected_to packings_path
    assert_equal "allocated", order.reload.status
    assert_equal 0, order.shipment_boxes.count
  end

  test "unpack action rejects an order that is not packed" do
    order = allocated_order("ORD-PK-005")

    post unpack_packing_path(order)
    assert_redirected_to packings_path
    assert_equal "allocated", order.reload.status
    follow_redirect!
    assert_match "箱割り済みの注文のみ取り消せます", response.body
  end
end
