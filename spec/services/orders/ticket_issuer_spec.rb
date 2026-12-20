# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::TicketIssuer do
  it "waits for ticket issuance before completing and recording a mixed order" do
    physical = create_stocked_product(code: "ISSUE-PHYSICAL", quantity: 5,
                                      price: 1_000, tax_rate: 10)
    ticket = create_ticket_product(code: "ISSUE-TICKET")
    order = create_order_with_lines(
      order_number: "ORD-ISSUE-MIX",
      lines: [ [ physical[:product], 1 ], [ ticket, 1 ] ]
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: physical[:warehouse]).call
    Shipping::BoxPacker.new(order).call

    box = order.shipment_boxes.first
    box.update!(status: "shipped")
    order.refresh_status_from_boxes!

    expect(order.reload.status).to eq("partially_shipped")
    expect(SalesRecord.where(order: order, kind: "sale")).to be_empty

    described_class.new(order).call

    expect(order.reload.status).to eq("shipped")
    expect(order).to be_tickets_issued
    expect(order.ticket_issuances).to have_attributes(size: 1)
    expect(order.ticket_issuances.first).to have_attributes(
      issuance_method: "qr", ticket_code: be_present
    )
    expect(SalesRecord.where(order: order, kind: "sale").count).to eq(2)
    issuance_count = order.ticket_issuances.count
    expect {
      described_class.new(order).call
    }.not_to change { SalesRecord.where(order: order, kind: "sale").count }
    expect(order.ticket_issuances.count).to eq(issuance_count)
  end

  it "issues a distinct numeric convenience-store code for every ticket" do
    ticket = create_ticket_product(code: "ISSUE-CONVENIENCE",
                                  ticket_issuance_method: "convenience_store")
    order = create_order_with_line(order_number: "ORD-ISSUE-CONV", product: ticket, quantity: 2)

    described_class.new(order).call

    expect(order.reload).to be_ticket_issued
    expect(order.ticket_issuances.pluck(:issuance_method)).to eq(%w[convenience_store] * 2)
    codes = order.ticket_issuances.pluck(:ticket_code)
    expect(codes).to all(match(/\A\d{12}\z/))
    expect(codes.uniq).to eq(codes)
    expect(ShipmentBox.where(order: order)).to be_empty
  end

  it "assigns requested-type seats randomly and displays the seat on issued tickets" do
    variant = create_ticket_product(code: "ISSUE-SEAT-TYPE")
    sales_unit = variant.product.product_plan.sales_unit
    sales_unit.update!(seat_type_selection_enabled: true)
    performance = create_ticket_performance(variant, "ISSUE-SEATS", 2)
    seats = create_venue_seats(performance.venue, "アリーナA", 2)
    order = create_paid_ticket_application(
      variant: variant, performance: performance, customer: customers(:cus_one),
      quantity: 2, seat_type: "アリーナA"
    )
    expect(seats.first.update(seat_number: 3)).to be(false)
    seats.first.reload

    described_class.new(order).call

    issued = order.reload.ticket_issuances.includes(:seat)
    expect(issued.map(&:seat_id).uniq.size).to eq(2)
    expect(issued.map { |ticket| ticket.seat.seat_type }.uniq).to eq(["アリーナA"])
    expect(issued.map(&:performance_id).uniq).to eq([performance.id])
    expect(issued.map { |ticket| ticket.seat.label }).to match_array(seats.map(&:label))
  end

  it "assigns unspecified applications from all available seat types" do
    variant = create_ticket_product(code: "ISSUE-ANY-SEAT")
    performance = create_ticket_performance(variant, "ANY-SEATS", 2)
    create_venue_seats(performance.venue, "アリーナA", 1)
    create_venue_seats(performance.venue, "スタンドA", 1)
    order = create_paid_ticket_application(
      variant: variant, performance: performance, customer: customers(:cus_one),
      quantity: 2
    )

    described_class.new(order).call

    expect(order.reload.ticket_issuances.includes(:seat).map { |ticket| ticket.seat.seat_type })
      .to match_array(%w[アリーナA スタンドA])
  end

  it "does not assign a seat to more than one winner for the same performance" do
    variant = create_ticket_product(code: "ISSUE-SEAT-UNIQUE")
    performance = create_ticket_performance(variant, "UNIQUE-SEATS", 2)
    create_venue_seats(performance.venue, "アリーナA", 2)
    first_application = create_ticket_application(
      variant: variant, performance: performance, customer: customers(:cus_one),
      quantity: 1
    )
    second_application = create_ticket_application(
      variant: variant, performance: performance, customer: customers(:cus_two),
      quantity: 1
    )
    sales_unit = variant.product.product_plan.sales_unit
    TicketLotteries::Draw.call(sales_unit: sales_unit, at: sales_unit.draw_at + 1.minute)
    first_order = confirm_ticket_application(first_application)
    second_order = confirm_ticket_application(second_application)

    described_class.new(first_order).call
    described_class.new(second_order).call

    seat_ids = TicketIssuance.where(performance: performance).pluck(:seat_id)
    expect(seat_ids.size).to eq(2)
    expect(seat_ids.uniq).to eq(seat_ids)
  end

  def create_ticket_performance(variant, code, capacity)
    Performance.create!(
      tour: variant.product.product_plan.sales_unit.tour,
      venue: variant.product.venue, code: code, starts_at: 10.days.from_now,
      ticket_capacity: capacity
    )
  end

  def create_venue_seats(venue, seat_type, count)
    (1..count).map do |number|
      Seat.create!(
        venue: venue, seat_type: seat_type, row_number: 1, seat_number: number
      )
    end
  end

  def create_paid_ticket_application(variant:, performance:, customer:, quantity:, seat_type: nil)
    application = create_ticket_application(
      variant: variant, performance: performance, customer: customer,
      quantity: quantity, seat_type: seat_type
    )
    sales_unit = variant.product.product_plan.sales_unit
    TicketLotteries::Draw.call(sales_unit: sales_unit, at: sales_unit.draw_at + 1.minute)
    confirm_ticket_application(application)
  end

  def create_ticket_application(variant:, performance:, customer:, quantity:, seat_type: nil)
    sales_unit = variant.product.product_plan.sales_unit
    TicketApplications::Create.call(
      sales_unit: sales_unit, customer: customer, quantity: quantity,
      choices: [
        {
          performance_id: performance.id, product_variant_id: variant.id,
          priority: 1, seat_type: seat_type
        }
      ]
    )
  end

  def confirm_ticket_application(application)
    TicketApplications::ConfirmPayment.call(
      application: application,
      payment_method: "bank_transfer",
      at: application.payment_deadline_at - 1.minute
    )
  end
end
