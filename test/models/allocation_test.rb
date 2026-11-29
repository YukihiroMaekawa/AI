# frozen_string_literal: true

require "test_helper"

class AllocationTest < ActiveSupport::TestCase
  def allocated_order(quantity: 25)
    order = create_order_with_line(
      order_number: "ORD-MDL-001", product: products(:one), quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  test "ordered sorts by location code then shelf code and preloads stock" do
    order = allocated_order
    ordered = order.allocations.ordered.to_a
    assert_equal 2, ordered.size
    keys = ordered.map { |a| [ a.stock.shelf.location.code, a.stock.shelf.code ] }
    assert_equal keys.sort, keys
    assert ordered.first.association(:stock).loaded?
  end
end
