# frozen_string_literal: true

require "test_helper"

class OrderTest < ActiveSupport::TestCase
  def build_order(number: "ORD-MDL-100")
    order = Order.new(
      order_number: number, recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    order.order_lines.build(product: products(:one), quantity: 1)
    order.save!
    order
  end

  def allocated_order(number: "ORD-MDL-101")
    create_allocated_order(
      order_number: number, product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  test "status must be one of the defined enum values" do
    order = build_order

    Order::STATUSES.each_key do |status|
      order.status = status
      assert order.valid?, "status=#{status} は有効なはず"
    end

    order.status = "bogus"
    assert_not order.valid?
    assert order.errors[:status].present?
  end

  test "an allocated order cannot change its header or lines" do
    order = allocated_order
    assert_equal "allocated", order.status

    assert_not order.update(recipient_name: "変更後")
    assert order.errors[:base].present?

    order.order_lines.build(product: products(:two), quantity: 1)
    assert_not order.save
    assert order.errors[:base].present?
  end

  test "a packed order cannot change its contents either" do
    order = allocated_order(number: "ORD-MDL-102")
    assert order.update(status: "packed")

    assert_not order.update(recipient_address: "変更後の住所")
    assert order.errors[:base].present?
  end

  test "normalize_lines skips blank rows and merges duplicate products" do
    lines = Order.normalize_lines([
      { product_id: "", quantity: 3 },
      { product_id: 0, quantity: 5 },
      { product_id: products(:one).id, quantity: 2 },
      { product_id: products(:one).id, quantity: 4 },
      { product_id: products(:two).id, quantity: 1 }
    ])

    assert_equal [ { product_id: products(:one).id, quantity: 6 },
                   { product_id: products(:two).id, quantity: 1 } ], lines
  end

  test "an allocated order with no content changes is valid" do
    order = allocated_order(number: "ORD-MDL-104")

    assert order.valid?
    assert order.save
  end

  test "an allocated order can still transition status" do
    order = allocated_order(number: "ORD-MDL-103")

    assert order.update(status: "packed")
  end

  test "box shipped predicates reflect the boxes' statuses" do
    order = create_packed_order(order_number: "ORD-MDL-201", product: products(:one), quantity: 5)

    assert_not order.any_box_shipped?
    assert_not order.all_boxes_shipped?

    order.shipment_boxes.first.update!(status: "shipped")
    assert order.any_box_shipped?
    assert order.all_boxes_shipped?
  end

  test "Warehouse.default returns the first warehouse by code" do
    assert_equal warehouses(:main), Warehouse.default
  end
end
