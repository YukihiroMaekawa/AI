# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::ShortageSimulator do
  # fixture の注文・入庫予定と干渉しないよう、対象注文は明示的に渡し、
  # 商品はテスト専用のものを使う（在庫・入庫予定のプールは商品単位のため）
  def simulate(orders)
    described_class.new(orders: Order.where(id: orders.map(&:id))).simulate
  end

  def create_inbound(product:, quantity:, scheduled_date:, status: "pending")
    schedule = InboundSchedule.new(
      schedule_number: "INB-SIM-#{SecureRandom.hex(3).upcase}",
      supplier: suppliers(:sup_one), warehouse: warehouses(:main),
      scheduled_date: scheduled_date, status: status
    )
    schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    schedule.save!
    schedule
  end

  it "judges allocatable when current stock covers the order" do
    data = create_stocked_product(code: "SIM-OK", quantity: 10)
    order = create_order_with_line(order_number: "ORD-SIM-OK", product: data[:product], quantity: 10)

    result = simulate([ order ]).first

    expect(result[:status]).to eq("allocatable")
    expect(result[:available_date]).to be_nil
    expect(result[:shortages]).to eq([])
  end

  it "judges inbound_covered in time when inbound arrives by the delivery date" do
    data = create_stocked_product(code: "SIM-IN-TIME", quantity: 3)
    create_inbound(product: data[:product], quantity: 5, scheduled_date: Date.new(2026, 12, 18))
    order = create_order_with_line(order_number: "ORD-SIM-IN-TIME", product: data[:product],
                                   quantity: 8, delivery_date: Date.new(2026, 12, 20))

    result = simulate([ order ]).first

    expect(result[:status]).to eq("inbound_covered")
    expect(result[:available_date]).to eq(Date.new(2026, 12, 18))
    expect(result[:in_time]).to be(true)
  end

  it "judges inbound_covered late when inbound arrives after the delivery date" do
    data = create_stocked_product(code: "SIM-LATE", quantity: 3)
    create_inbound(product: data[:product], quantity: 5, scheduled_date: Date.new(2026, 12, 25))
    order = create_order_with_line(order_number: "ORD-SIM-LATE", product: data[:product],
                                   quantity: 8, delivery_date: Date.new(2026, 12, 20))

    result = simulate([ order ]).first

    expect(result[:status]).to eq("inbound_covered")
    expect(result[:available_date]).to eq(Date.new(2026, 12, 25))
    expect(result[:in_time]).to be(false)
  end

  it "judges shortage with shortage details when stock and inbound are not enough" do
    data = create_stocked_product(code: "SIM-SHORT", quantity: 3)
    create_inbound(product: data[:product], quantity: 2, scheduled_date: Date.new(2026, 12, 18))
    order = create_order_with_line(order_number: "ORD-SIM-SHORT", product: data[:product], quantity: 8)

    result = simulate([ order ]).first

    expect(result[:status]).to eq("shortage")
    expect(result[:shortages]).to eq([
      { "sales_code" => "SIM-SHORT", "product_name" => "商品SIM-SHORT",
        "required_quantity" => 8, "shortage_quantity" => 3 }
    ])
  end

  it "allocates to the earlier delivery date first when orders compete" do
    data = create_stocked_product(code: "SIM-COMPETE", quantity: 10)
    early = create_order_with_line(order_number: "ORD-SIM-EARLY", product: data[:product],
                                   quantity: 8, delivery_date: Date.new(2026, 12, 20))
    late = create_order_with_line(order_number: "ORD-SIM-LATE-ORDER", product: data[:product],
                                  quantity: 8, delivery_date: Date.new(2026, 12, 25))

    results = simulate([ late, early ])

    expect(results.map { |r| [ r[:order_number], r[:status] ] }).to eq([
      [ "ORD-SIM-EARLY", "allocatable" ],
      [ "ORD-SIM-LATE-ORDER", "shortage" ]
    ])
    expect(results.last[:shortages].first["shortage_quantity"]).to eq(6)
  end

  it "does not consume stock for a shortage order, so a later smaller order can be covered" do
    data = create_stocked_product(code: "SIM-SKIP", quantity: 5)
    big = create_order_with_line(order_number: "ORD-SIM-BIG", product: data[:product],
                                 quantity: 8, delivery_date: Date.new(2026, 12, 20))
    small = create_order_with_line(order_number: "ORD-SIM-SMALL", product: data[:product],
                                   quantity: 5, delivery_date: Date.new(2026, 12, 25))

    results = simulate([ big, small ])

    expect(results.map { |r| r[:status] }).to eq(%w[shortage allocatable])
  end

  it "excludes expired stock from the available quantity" do
    data = create_stocked_product(code: "SIM-EXPIRED", quantity: 10)
    data[:stock].update!(expiry_date: Date.current - 1, expired_quantity: 10)
    order = create_order_with_line(order_number: "ORD-SIM-EXPIRED", product: data[:product], quantity: 1)

    result = simulate([ order ]).first

    expect(result[:status]).to eq("shortage")
    expect(result[:shortages].first["shortage_quantity"]).to eq(1)
  end

  it "excludes already allocated stock from the available quantity" do
    data = create_stocked_product(code: "SIM-ALLOCATED", quantity: 10, allocated_quantity: 7)
    order = create_order_with_line(order_number: "ORD-SIM-ALLOCATED", product: data[:product], quantity: 4)

    result = simulate([ order ]).first

    expect(result[:status]).to eq("shortage")
    expect(result[:shortages].first["shortage_quantity"]).to eq(1)
  end

  it "spans multiple inbound schedules and reports the latest date used" do
    data = create_stocked_product(code: "SIM-MULTI-INBOUND", quantity: 0)
    create_inbound(product: data[:product], quantity: 3, scheduled_date: Date.new(2026, 12, 16))
    create_inbound(product: data[:product], quantity: 3, scheduled_date: Date.new(2026, 12, 19))
    create_inbound(product: data[:product], quantity: 10, scheduled_date: Date.new(2026, 12, 28))
    order = create_order_with_line(order_number: "ORD-SIM-MULTI", product: data[:product],
                                   quantity: 5, delivery_date: Date.new(2026, 12, 20))

    result = simulate([ order ]).first

    expect(result[:status]).to eq("inbound_covered")
    expect(result[:available_date]).to eq(Date.new(2026, 12, 19))
    expect(result[:in_time]).to be(true)
  end

  it "ignores received inbound schedules" do
    data = create_stocked_product(code: "SIM-RECEIVED", quantity: 0)
    create_inbound(product: data[:product], quantity: 10,
                   scheduled_date: Date.new(2026, 12, 16), status: "received")
    order = create_order_with_line(order_number: "ORD-SIM-RECEIVED", product: data[:product], quantity: 5)

    expect(simulate([ order ]).first[:status]).to eq("shortage")
  end

  it "judges multi-line orders by all lines and lists only short lines" do
    covered = create_stocked_product(code: "SIM-LINE-OK", quantity: 10)
    short = create_stocked_product(code: "SIM-LINE-SHORT", quantity: 1)
    order = create_order_with_line(order_number: "ORD-SIM-LINES", product: covered[:product], quantity: 5)
    order.order_lines.create!(product_variant: short[:product], quantity: 3)

    result = simulate([ order ]).first

    expect(result[:status]).to eq("shortage")
    expect(result[:shortages].map { |s| s["sales_code"] }).to eq([ "SIM-LINE-SHORT" ])
  end

  it "ignores ticket lines when judging and consuming inventory" do
    data = create_stocked_product(code: "SIM-MIX-PHYSICAL", quantity: 5)
    ticket = create_ticket_product(code: "SIM-MIX-TICKET")
    order = create_order_with_line(order_number: "ORD-SIM-MIXED",
                                   product: data[:product], quantity: 5)
    order.order_lines.create!(product_variant: ticket, quantity: 2)

    result = simulate([ order ]).first

    expect(result[:status]).to eq("allocatable")
    expect(result[:shortages]).to eq([])
  end

  it "persists the run and results with summary counts on call" do
    data = create_stocked_product(code: "SIM-PERSIST", quantity: 5)
    ok = create_order_with_line(order_number: "ORD-SIM-PERSIST-OK", product: data[:product],
                                quantity: 5, delivery_date: Date.new(2026, 12, 20))
    short = create_order_with_line(order_number: "ORD-SIM-PERSIST-SHORT", product: data[:product],
                                   quantity: 5, delivery_date: Date.new(2026, 12, 25))
    batch = BatchRun.create!(kind: "shortage_simulation", total_count: 2)

    run = described_class.new(orders: Order.where(id: [ ok.id, short.id ]))
                         .call(batch_run: batch, trigger: "manual")

    expect(run.orders_count).to eq(2)
    expect(run.allocatable_count).to eq(1)
    expect(run.inbound_covered_count).to eq(0)
    expect(run.shortage_count).to eq(1)
    expect(run.results.in_delivery_order.map(&:order_number))
      .to eq(%w[ORD-SIM-PERSIST-OK ORD-SIM-PERSIST-SHORT])
    expect(run.results.last.shortages.first["shortage_quantity"]).to eq(5)
  end
end
