# frozen_string_literal: true

require "rails_helper"

RSpec.describe PackingRun do
  def build_box(run:, order:, sequence:, slip_number:)
    ShipmentBox.create!(order: order, packing_run: run, sequence: sequence,
                        delivery_type: "normal", slip_number: slip_number,
                        status: "packed")
  end

  it "boxes_count and orders_count count boxes and distinct orders" do
    run = PackingRun.create!
    order_a = create_order_with_line(order_number: "ORD-RUN-001",
                                     product: products(:one), quantity: 1)
    order_b = create_order_with_line(order_number: "ORD-RUN-002",
                                     product: products(:one), quantity: 1)
    build_box(run: run, order: order_a, sequence: 1, slip_number: "DSP-RUN-001-01")
    build_box(run: run, order: order_a, sequence: 2, slip_number: "DSP-RUN-001-02")
    build_box(run: run, order: order_b, sequence: 1, slip_number: "DSP-RUN-002-01")

    expect(run.boxes_count).to eq(3)
    expect(run.orders_count).to eq(2)
  end

  it "exported? is true once exported_at is set" do
    run = PackingRun.create!
    expect(run.exported?).to be_falsey

    run.update!(exported_at: Time.current)

    expect(run.reload.exported?).to be_truthy
  end

  it "recent returns newer runs first" do
    older = PackingRun.create!
    newer = PackingRun.create!

    expect(PackingRun.recent.first).to eq(newer)
    expect(PackingRun.recent.index(newer)).to be < PackingRun.recent.index(older)
  end
end
