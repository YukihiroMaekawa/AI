# frozen_string_literal: true

require "test_helper"

class ShipmentBoxTest < ActiveSupport::TestCase
  def build_box(order:, run:, sequence: 1, slip_number: "DSP-BOX-001-01", **attrs)
    ShipmentBox.new({
      order: order, packing_run: run, sequence: sequence,
      delivery_type: "normal", slip_number: slip_number, status: "packed"
    }.merge(attrs))
  end

  def build_order(number)
    create_order_with_line(order_number: number, product: products(:one), quantity: 1)
  end

  test "a box with valid attributes can be saved" do
    box = build_box(order: build_order("ORD-BOX-001"), run: PackingRun.create!)
    assert box.valid?
    assert box.save
  end

  test "slip number must be present and unique" do
    run = PackingRun.create!
    build_box(order: build_order("ORD-BOX-002"), run: run).save!

    duplicate = build_box(order: build_order("ORD-BOX-003"), run: run)
    assert_not duplicate.valid?
    assert duplicate.errors[:slip_number].present?

    missing = build_box(order: build_order("ORD-BOX-004"), run: run, slip_number: nil)
    assert_not missing.valid?
    assert missing.errors[:slip_number].present?
  end

  test "delivery type and status must be known values" do
    order = build_order("ORD-BOX-005")
    run = PackingRun.create!

    ShipmentBox::DELIVERY_TYPES.each_key do |type|
      assert build_box(order: order, run: run, delivery_type: type).valid?, type
    end
    assert_not build_box(order: order, run: run, delivery_type: "drone").valid?

    ShipmentBox::STATUSES.each_key do |status|
      assert build_box(order: order, run: run, status: status).valid?, status
    end
    assert_not build_box(order: order, run: run, status: "delivered").valid?
  end

  test "sequence is required" do
    box = build_box(order: build_order("ORD-BOX-006"), run: PackingRun.create!, sequence: nil)
    assert_not box.valid?
    assert box.errors[:sequence].present?
  end

  test "labels return Japanese names and shipped? reflects the status" do
    box = build_box(order: build_order("ORD-BOX-007"), run: PackingRun.create!,
                    delivery_type: "cool")
    assert_equal "クール便", box.delivery_type_label
    assert_equal "箱割り済", box.status_label
    assert_not box.shipped?

    box.status = "shipped"
    assert_equal "出庫済", box.status_label
    assert box.shipped?
  end

  test "ordered sorts boxes by sequence" do
    run = PackingRun.create!
    order = build_order("ORD-BOX-008")
    build_box(order: order, run: run, sequence: 2, slip_number: "DSP-BOX-008-02").save!
    build_box(order: order, run: run, sequence: 1, slip_number: "DSP-BOX-008-01").save!

    assert_equal [ 1, 2 ], order.shipment_boxes.ordered.map(&:sequence)
  end
end
