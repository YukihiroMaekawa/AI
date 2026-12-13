# frozen_string_literal: true

require "rails_helper"

RSpec.describe ReturnReason do
  it "requires a unique code and a name" do
    expect(ReturnReason.new(code: "defective", name: "重複")).not_to be_valid
    expect(ReturnReason.new(code: "", name: "x")).not_to be_valid
    expect(ReturnReason.new(code: "lost", name: "")).not_to be_valid
    expect(ReturnReason.new(code: "lost", name: "紛失")).to be_valid
  end

  it "builds a label from code and name" do
    expect(return_reasons(:defective).label).to eq("defective 不良品")
  end

  it "cannot be destroyed while return history references it" do
    order = create_packed_order(order_number: "ORD-RET-001", product: products(:one),
                                quantity: 5, inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:transit_damage))

    reason = return_reasons(:transit_damage)
    expect(reason.destroy).to be(false)
    expect(reason.errors[:base]).to include("返品履歴が存在する返品理由は削除できません")
  end

  it "searches by code and name" do
    expect(ReturnReason.search(code: "def")).to eq([ return_reasons(:defective) ])
    expect(ReturnReason.search(name: "誤")).to eq([ return_reasons(:wrong_delivery) ])
    expect(ReturnReason.search).to eq(ReturnReason.ordered.to_a)
  end
end
