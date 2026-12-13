# frozen_string_literal: true

require "rails_helper"

RSpec.describe ShipmentReturn do
  def shipped_box(order_number: "ORD-RET-101")
    order = create_packed_order(order_number: order_number, product: products(:one),
                                quantity: 5, inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box
  end

  it "is valid for a shipped box with a reason" do
    record = ShipmentReturn.new(shipment_box: shipped_box, return_reason: return_reasons(:defective))
    expect(record).to be_valid
  end

  it "rejects a box that is not shipped yet" do
    order = create_packed_order(order_number: "ORD-RET-102", product: products(:one),
                                quantity: 5, inspect: true)
    box = order.shipment_boxes.first
    record = ShipmentReturn.new(shipment_box: box, return_reason: return_reasons(:defective))
    expect(record).not_to be_valid
    expect(record.errors[:shipment_box]).to be_present
  end

  it "rejects a second return for the same box" do
    box = shipped_box(order_number: "ORD-RET-103")
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    duplicate = ShipmentReturn.new(shipment_box: box, return_reason: return_reasons(:customer))
    expect(duplicate).not_to be_valid
  end

  it "requires a reason" do
    record = ShipmentReturn.new(shipment_box: shipped_box(order_number: "ORD-RET-104"))
    expect(record).not_to be_valid
  end

  it "marks the box as returned" do
    box = shipped_box(order_number: "ORD-RET-105")
    expect(box.returned?).to be(false)
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    expect(box.reload.returned?).to be(true)
  end

  it "is restockable and cancellable until restocked" do
    box = shipped_box(order_number: "ORD-RET-106")
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    expect(record.restocked?).to be(false)
    expect(record.restockable?).to be(true)
    expect(record.cancellable?).to be(true)

    Shipping::ReturnRestocker.new(record).call

    expect(record.reload.restocked?).to be(true)
    expect(record.restockable?).to be(false)
    expect(record.cancellable?).to be(false)
  end
end
