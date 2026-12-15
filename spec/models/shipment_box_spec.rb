# frozen_string_literal: true

require "rails_helper"

RSpec.describe ShipmentBox do
  def build_box(order:, run:, sequence: 1, slip_number: "DSP-BOX-001-01", **attrs)
    ShipmentBox.new({
      order: order, packing_run: run, sequence: sequence,
      delivery_type: "normal", slip_number: slip_number, status: "packed"
    }.merge(attrs))
  end

  def build_order(number)
    create_order_with_line(order_number: number, product: products(:one), quantity: 1)
  end

  it "a box with valid attributes can be saved" do
    box = build_box(order: build_order("ORD-BOX-001"), run: PackingRun.create!)
    expect(box.valid?).to be_truthy
    expect(box.save).to be_truthy
  end

  it "slip number must be present and unique" do
    run = PackingRun.create!
    build_box(order: build_order("ORD-BOX-002"), run: run).save!

    duplicate = build_box(order: build_order("ORD-BOX-003"), run: run)
    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:slip_number]).to be_present

    missing = build_box(order: build_order("ORD-BOX-004"), run: run, slip_number: nil)
    expect(missing.valid?).to be_falsey
    expect(missing.errors[:slip_number]).to be_present
  end

  it "delivery type and status must be known values" do
    order = build_order("ORD-BOX-005")
    run = PackingRun.create!

    ShipmentBox::DELIVERY_TYPES.each_key do |type|
      expect(build_box(order: order, run: run, delivery_type: type).valid?).to be_truthy, type
    end
    expect(build_box(order: order, run: run, delivery_type: "drone").valid?).to be_falsey

    ShipmentBox::STATUSES.each_key do |status|
      expect(build_box(order: order, run: run, status: status).valid?).to be_truthy, status
    end
    expect(build_box(order: order, run: run, status: "delivered").valid?).to be_falsey
  end

  it "sequence is required" do
    box = build_box(order: build_order("ORD-BOX-006"), run: PackingRun.create!, sequence: nil)
    expect(box.valid?).to be_falsey
    expect(box.errors[:sequence]).to be_present
  end

  it "labels return Japanese names and shipped? reflects the status" do
    box = build_box(order: build_order("ORD-BOX-007"), run: PackingRun.create!,
                    delivery_type: "cool")
    expect(box.delivery_type_label).to eq("クール便")
    expect(box.status_label).to eq("箱割り済")
    expect(box.shipped?).to be_falsey

    box.status = "shipped"
    expect(box.status_label).to eq("出庫済")
    expect(box.shipped?).to be_truthy
  end

  it "status predicates and shipped_or_returned scope share one definition" do
    run = PackingRun.create!
    packed = build_box(order: build_order("ORD-BOX-009"), run: run,
                       slip_number: "DSP-BOX-009-01")
    packed.save!
    shipped = build_box(order: build_order("ORD-BOX-010"), run: run,
                        slip_number: "DSP-BOX-010-01", status: "shipped")
    shipped.save!
    returned = build_box(order: build_order("ORD-BOX-011"), run: run,
                         slip_number: "DSP-BOX-011-01", status: "returned")
    returned.save!

    expect(packed.packed?).to be(true)
    expect(packed.shipped_or_returned?).to be(false)
    expect(shipped.shipped_or_returned?).to be(true)
    expect(returned.shipped_or_returned?).to be(true)
    expect(ShipmentBox.shipped_or_returned).to contain_exactly(shipped, returned)
    expect(ShipmentBox.packed).to contain_exactly(packed)
  end

  it "ordered sorts boxes by sequence" do
    run = PackingRun.create!
    order = build_order("ORD-BOX-008")
    build_box(order: order, run: run, sequence: 2, slip_number: "DSP-BOX-008-02").save!
    build_box(order: order, run: run, sequence: 1, slip_number: "DSP-BOX-008-01").save!

    # 明細の無い箱は注文の shipment_boxes（明細経由）には出ないため、スコープ自体を検証する
    expect(ShipmentBox.where(order: order).ordered.map(&:sequence)).to eq([ 1, 2 ])
  end
end
