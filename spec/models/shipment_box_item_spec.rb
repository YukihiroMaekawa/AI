# frozen_string_literal: true

require "rails_helper"

RSpec.describe ShipmentBoxItem do
  before do
    order = create_order_with_line(
      order_number: "ORD-ITEM-001", product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    @allocation = order.allocations.first
    @box = ShipmentBox.create!(
      order: order, packing_run: PackingRun.create!, sequence: 1,
      delivery_type: "normal", slip_number: "DSP-ITEM-001-01", status: "packed"
    )
  end

  it "quantity must be a positive integer" do
    [ 0, -1, 1.5, nil ].each do |quantity|
      item = ShipmentBoxItem.new(shipment_box: @box, allocation: @allocation,
                                 source_shelf: @allocation.stock.shelf, quantity: quantity)
      expect(item.valid?).to be_falsey, "quantity=#{quantity.inspect} は無効なはず"
      expect(item.errors[:quantity]).to be_present
    end

    expect(ShipmentBoxItem.new(shipment_box: @box, allocation: @allocation,
                               source_shelf: @allocation.stock.shelf, quantity: 1).valid?).to be_truthy
  end

  it "an item links a box to part of an allocation" do
    item = ShipmentBoxItem.create!(shipment_box: @box, allocation: @allocation,
                                   source_shelf: @allocation.stock.shelf, quantity: 2)

    expect(@box.items.reload).to eq([ item ])
    expect(@allocation.shipment_box_items.reload).to eq([ item ])
    expect(@box.items.sum(&:quantity)).to eq(2)
  end
end
