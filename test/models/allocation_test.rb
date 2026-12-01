# frozen_string_literal: true

require "test_helper"

class AllocationTest < ActiveSupport::TestCase
  def allocated_order(quantity: 25)
    create_allocated_order(
      order_number: "ORD-MDL-001", product: products(:one), quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  test "ordered sorts by location code then shelf code and preloads stock" do
    order = allocated_order
    ordered = order.allocations.ordered.to_a
    assert_equal 2, ordered.size
    keys = ordered.map { |a| [ a.stock.shelf.location.code, a.stock.shelf.code ] }
    assert_equal keys.sort, keys
    assert ordered.first.association(:stock).loaded?
  end

  test "the same stock cannot be allocated twice to one order line" do
    order = allocated_order
    line = order.order_lines.first
    stock = order.allocations.first.stock

    duplicate = Allocation.new(order_line: line, stock: stock, quantity: 1)

    assert_not duplicate.valid?
    assert duplicate.errors[:stock_id].present?
  end

  test "inspected? reflects whether inspected_at is set" do
    allocation = allocated_order.allocations.first
    assert_not allocation.inspected?

    allocation.update!(inspected_at: Time.current)
    assert allocation.reload.inspected?
  end

  test "quantity must be positive" do
    order = allocated_order
    line = order.order_lines.first

    allocation = Allocation.new(order_line: line, stock: stocks(:b_001), quantity: 0)

    assert_not allocation.valid?
    assert allocation.errors[:quantity].present?
  end
end
