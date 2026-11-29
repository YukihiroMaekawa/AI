# frozen_string_literal: true

require "test_helper"

class AllocationSerializerTest < ActiveSupport::TestCase
  setup do
    order = create_order_with_line(
      order_number: "ORD-SER-001", product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    @allocation = order.allocations.first
    @serializer = AllocationSerializer.new(@allocation)
  end

  test "labels come from stock, shelf and location" do
    assert_equal "A001 第1倉庫", @serializer.location_label
    assert_equal "棚001", @serializer.shelf_label
    assert_equal "SKU-001", @serializer.product_code
    assert_equal "商品A", @serializer.product_name
    assert_includes @serializer.product_label, "SKU-001"
  end

  test "base hash has the shared keys" do
    base = @serializer.base
    assert_equal "A001 第1倉庫", base[:location_label]
    assert_equal "棚001", base[:shelf_label]
    assert_equal 5, base[:quantity]
  end

  test "inspected reflects inspected_at" do
    assert_equal false, @serializer.inspected
    @allocation.update!(inspected_at: Time.current)
    assert_equal true, AllocationSerializer.new(@allocation).inspected
  end
end
