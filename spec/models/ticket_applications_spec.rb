# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ticket application models" do
  it "keeps a sales-unit application window inside every linked product plan" do
    variant = create_ticket_product(code: "TICKET-WINDOW")
    sales_unit = variant.product.product_plan.sales_unit
    now = Time.current
    plan = variant.product.product_plan
    plan.update!(
      sales_start_on: now.to_date, sales_end_on: (now + 5.days).to_date
    )

    sales_unit.application_starts_at = now - 1.day

    expect(sales_unit).not_to be_valid
    expect(sales_unit.errors[:base]).to include("販売単位の申込期間は商品企画の販売期間内に設定してください")
  end

  it "prevents reducing performance capacity below active and paid winners" do
    variant = create_ticket_product(code: "TICKET-CAPACITY")
    sales_unit = variant.product.product_plan.sales_unit
    performance = Performance.create!(
      tour: sales_unit.tour, venue: variant.product.venue, code: "CAPACITY",
      starts_at: 10.days.from_now, ticket_capacity: 2
    )
    2.times do |index|
      Seat.create!(
        venue: performance.venue, seat_type: "一般", row_number: 1, seat_number: index + 1
      )
    end
    application = TicketApplications::Create.call(
      sales_unit: sales_unit, customer: customers(:cus_one), quantity: 2,
      choices: [
        { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
      ]
    )
    TicketLotteries::Draw.call(sales_unit: sales_unit, at: sales_unit.draw_at + 1.minute)

    expect(application.reload.status).to eq("won")
    expect { performance.update!(ticket_capacity: 1) }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
