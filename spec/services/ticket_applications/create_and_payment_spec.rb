# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ticket application creation and payment" do
  def setup_ticket
    variant = create_ticket_product(code: "TICKET-PAYMENT")
    performance = Performance.create!(
      tour: variant.product.product_plan.sales_unit.tour,
      venue: variant.product.venue,
      code: "PAYMENT",
      starts_at: 10.days.from_now,
      ticket_capacity: 4
    )
    (1..4).each do |number|
      Seat.create!(
        venue: performance.venue, seat_type: "一般", row_number: 1, seat_number: number
      )
    end
    [ variant, performance ]
  end

  def move_sale_window_to_tomorrow(sales_unit)
    starts_at = Date.tomorrow.in_time_zone.change(hour: 10)
    ends_at = starts_at + 1.hour
    draw_at = ends_at + 1.hour
    payment_deadline_at = draw_at + 3.days
    sales_unit.update!(
      application_starts_at: starts_at,
      application_ends_at: ends_at,
      draw_at: draw_at,
      payment_deadline_at: payment_deadline_at
    )
    sales_unit.product_plans.reset.first.update!(
      sales_start_on: starts_at.to_date,
      sales_end_on: starts_at.to_date
    )
    [ starts_at, ends_at, draw_at, payment_deadline_at ]
  end

  it "creates one priced order and payment for a confirmed winner" do
    variant, performance = setup_ticket
    sales_unit = variant.product.product_plan.sales_unit
    starts_at, _ends_at, draw_at, payment_deadline_at = move_sale_window_to_tomorrow(sales_unit)
    application = TicketApplications::Create.call(
      sales_unit: sales_unit, customer: customers(:cus_one), quantity: 2,
      choices: [
        { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
      ],
      at: starts_at + 1.minute
    )
    TicketLotteries::Draw.call(sales_unit: sales_unit, at: draw_at + 1.minute)

    order = TicketApplications::ConfirmPayment.call(
      application: application, payment_method: "bank_transfer",
      at: payment_deadline_at - 1.hour
    )

    expect(application.reload.status).to eq("paid")
    expect(application.order).to eq(order)
    expect(order.order_lines.first.quantity).to eq(2)
    expect(order.order_lines.first.unit_price).to eq(sales_unit.price)
    expect(order.order_payment.amount).to eq(order.total_amount)
    expect(TicketApplicationMailer.result(application).subject).to include("当選")
    expect {
      expect(TicketApplications::ConfirmPayment.call(
        application: application, payment_method: "bank_transfer"
      )).to eq(order)
    }.not_to change(Order, :count)
  end

  it "expires unpaid winners and rejects payment after the deadline" do
    variant, performance = setup_ticket
    sales_unit = variant.product.product_plan.sales_unit
    application = TicketApplications::Create.call(
      sales_unit: sales_unit, customer: customers(:cus_one), quantity: 1,
      choices: [
        { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
      ]
    )
    TicketLotteries::Draw.call(sales_unit: sales_unit, at: sales_unit.draw_at + 1.minute)
    TicketApplications::Expire.call(at: application.payment_deadline_at)

    expect(application.reload.status).to eq("expired")
    expect {
      TicketApplications::ConfirmPayment.call(
        application: application, payment_method: "bank_transfer",
        at: application.payment_deadline_at + 1.second
      )
    }.to raise_error(TicketApplications::ConfirmPayment::InvalidStatus)
  end

  it "allocates a first-come application immediately and refuses sold-out requests" do
    variant, performance = setup_ticket
    sales_unit = variant.product.product_plan.sales_unit
    sales_unit.update!(sale_method: "first_come")
    performance.update!(ticket_capacity: 1)

    application = TicketApplications::Create.call(
      sales_unit: sales_unit, customer: customers(:cus_one), quantity: 1,
      choices: [
        { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
      ]
    )

    expect(application.status).to eq("won")
    expect {
      TicketApplications::Create.call(
        sales_unit: sales_unit, customer: customers(:cus_two), quantity: 1,
        choices: [
          { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
        ]
      )
    }.to raise_error(TicketApplications::Allocator::SoldOut)
    expect(TicketApplication.count).to eq(1)
  end
end
