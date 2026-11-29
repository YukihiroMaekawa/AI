# frozen_string_literal: true

require "test_helper"

class PackingRunTest < ActiveSupport::TestCase
  def build_box(run:, order:, sequence:, slip_number:)
    ShipmentBox.create!(order: order, packing_run: run, sequence: sequence,
                        delivery_type: "normal", slip_number: slip_number,
                        status: "packed")
  end

  test "boxes_count and orders_count count boxes and distinct orders" do
    run = PackingRun.create!
    order_a = create_order_with_line(order_number: "ORD-RUN-001",
                                     product: products(:one), quantity: 1)
    order_b = create_order_with_line(order_number: "ORD-RUN-002",
                                     product: products(:one), quantity: 1)
    build_box(run: run, order: order_a, sequence: 1, slip_number: "DSP-RUN-001-01")
    build_box(run: run, order: order_a, sequence: 2, slip_number: "DSP-RUN-001-02")
    build_box(run: run, order: order_b, sequence: 1, slip_number: "DSP-RUN-002-01")

    assert_equal 3, run.boxes_count
    assert_equal 2, run.orders_count
  end

  test "exported? is true once exported_at is set" do
    run = PackingRun.create!
    assert_not run.exported?

    run.update!(exported_at: Time.current)

    assert run.reload.exported?
  end

  test "recent returns newer runs first" do
    older = PackingRun.create!
    newer = PackingRun.create!

    assert_equal newer, PackingRun.recent.first
    assert_operator PackingRun.recent.index(newer), :<, PackingRun.recent.index(older)
  end
end
