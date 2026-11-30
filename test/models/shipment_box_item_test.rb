# frozen_string_literal: true

require "test_helper"

class ShipmentBoxItemTest < ActiveSupport::TestCase
  setup do
    order = create_order_with_line(
      order_number: "ORD-ITEM-001", product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    @allocation = order.allocations.first
    @box = ShipmentBox.create!(
      order: order, packing_run: PackingRun.create!, sequence: 1,
      delivery_type: "normal", slip_number: "DSP-ITEM-001-01", status: "packed"
    )
  end

  test "quantity must be a positive integer" do
    [ 0, -1, 1.5, nil ].each do |quantity|
      item = ShipmentBoxItem.new(shipment_box: @box, allocation: @allocation, quantity: quantity)
      assert_not item.valid?, "quantity=#{quantity.inspect} は無効なはず"
      assert item.errors[:quantity].present?
    end

    assert ShipmentBoxItem.new(shipment_box: @box, allocation: @allocation, quantity: 1).valid?
  end

  test "an item links a box to part of an allocation" do
    item = ShipmentBoxItem.create!(shipment_box: @box, allocation: @allocation, quantity: 2)

    assert_equal [ item ], @box.items.reload
    assert_equal [ item ], @allocation.shipment_box_items.reload
    assert_equal 2, @box.items.sum(&:quantity)
  end
end
