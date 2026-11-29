# frozen_string_literal: true

require "test_helper"

class OrderLineTest < ActiveSupport::TestCase
  test "quantity must be a positive integer" do
    order = create_order_with_line(order_number: "ORD-LINE-001",
                                   product: products(:one), quantity: 1)

    [ 0, -1, 1.5, nil ].each do |quantity|
      line = order.order_lines.build(product: products(:two), quantity: quantity)
      assert_not line.valid?, "quantity=#{quantity.inspect} は無効なはず"
      assert line.errors[:quantity].present?
    end
  end

  test "the same product cannot appear twice in one order" do
    order = create_order_with_line(order_number: "ORD-LINE-002",
                                   product: products(:one), quantity: 1)

    duplicate = order.order_lines.build(product: products(:one), quantity: 1)

    assert_not duplicate.valid?
    assert duplicate.errors[:product_id].present?
  end

  test "the same product can be ordered in different orders" do
    create_order_with_line(order_number: "ORD-LINE-003",
                           product: products(:one), quantity: 1)

    other = create_order_with_line(order_number: "ORD-LINE-004",
                                   product: products(:one), quantity: 2)
    assert other.persisted?
    assert_equal 1, other.order_lines.size
  end
end
