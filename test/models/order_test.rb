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
    order = create_order_with_line(
      order_number: number, product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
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

  test "an allocated order can still transition status and update its slip number" do
    order = allocated_order(number: "ORD-MDL-103")

    assert order.update(slip_number: "DSP-20991231-000099")
    assert order.update(status: "packed")
  end

  test "generate_slip_number! assigns a DSP number once and keeps it" do
    order = build_order(number: "ORD-MDL-104")
    assert_nil order.slip_number

    order.generate_slip_number!

    expected = "DSP-#{Time.zone.today.strftime('%Y%m%d')}-#{format('%06d', order.id % 1_000_000)}"
    assert_equal expected, order.slip_number

    order.generate_slip_number!
    assert_equal expected, order.reload.slip_number
  end
end
