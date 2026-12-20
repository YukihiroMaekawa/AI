# frozen_string_literal: true

require "rails_helper"

RSpec.describe TicketLotteries::Draw do
  def create_performance(variant:, code:, capacity:, seat_count: capacity)
    performance = Performance.create!(
      tour: variant.product.product_plan.sales_unit.tour,
      venue: variant.product.venue,
      code: code,
      starts_at: 10.days.from_now,
      ticket_capacity: capacity
    )
    (1..seat_count).each do |number|
      Seat.find_or_create_by!(
        venue: performance.venue, seat_type: "一般", row_number: 1, seat_number: number
      )
    end
    performance
  end

  def create_application(variant:, customer:, quantity:, performances:, seat_type: nil)
    TicketApplications::Create.call(
      sales_unit: variant.product.product_plan.sales_unit,
      customer: customer,
      quantity: quantity,
      choices: performances.each_with_index.map do |performance, index|
        {
          performance_id: performance.id, product_variant_id: variant.id,
          priority: index + 1, seat_type: seat_type
        }
      end
    )
  end

  def draw_at(variant)
    variant.product.product_plan.sales_unit.draw_at + 1.minute
  end

  it "awards the first preferred performance that can fit the full quantity" do
    variant = create_ticket_product(code: "LOTTERY-RANKED")
    first = create_performance(variant: variant, code: "SMALL", capacity: 1)
    second = create_performance(variant: variant, code: "FITS", capacity: 2)
    application = create_application(
      variant: variant, customer: customers(:cus_one), quantity: 2,
      performances: [ first, second ]
    )

    described_class.call(
      sales_unit: variant.product.product_plan.sales_unit, at: draw_at(variant)
    )

    expect(application.reload.status).to eq("won")
    expect(application.winning_choice.performance).to eq(second)
    expect(application.application_choices.pluck(:result)).to eq(%w[lost won])
  end

  it "never allocates more tickets than capacity when applications compete" do
    variant = create_ticket_product(code: "LOTTERY-CAPACITY")
    performance = create_performance(variant: variant, code: "LIMITED", capacity: 3)
    applications = [
      create_application(variant: variant, customer: customers(:cus_one), quantity: 2,
                         performances: [ performance ]),
      create_application(variant: variant, customer: customers(:cus_two), quantity: 2,
                         performances: [ performance ])
    ]

    described_class.call(
      sales_unit: variant.product.product_plan.sales_unit, at: draw_at(variant)
    )

    expect(applications.map { |application| application.reload.status }.sort)
      .to eq(%w[lost won])
    expect(applications.select { |application| application.status == "won" }
                       .sum(&:quantity)).to eq(2)
    expect(ApplicationChoice.where(performance: performance, result: "won")
                            .joins(:ticket_application).sum("ticket_applications.quantity"))
      .to eq(2)
  end

  it "does not rerun or roll over an unpaid allocation after the draw" do
    variant = create_ticket_product(code: "LOTTERY-NO-ROLLOVER")
    performance = create_performance(variant: variant, code: "FULL", capacity: 1)
    application = create_application(
      variant: variant, customer: customers(:cus_one), quantity: 2,
      performances: [ performance ]
    )
    sales_unit = variant.product.product_plan.sales_unit

    described_class.call(sales_unit: sales_unit, at: draw_at(variant))
    performance.update!(ticket_capacity: 2)
    described_class.call(sales_unit: sales_unit, at: draw_at(variant) + 1.day)

    expect(application.reload.status).to eq("lost")
    expect(sales_unit.reload.lottery_drawn_at).to be_present
  end

  it "limits a requested seat type to that type's available seats" do
    variant = create_ticket_product(code: "LOTTERY-SEAT-TYPE")
    sales_unit = variant.product.product_plan.sales_unit
    sales_unit.update!(seat_type_selection_enabled: true)
    performance = create_performance(variant: variant, code: "SEAT-TYPE", capacity: 4)
    Seat.create!(venue: performance.venue, seat_type: "アリーナA", row_number: 1, seat_number: 1)
    Seat.create!(venue: performance.venue, seat_type: "スタンドA", row_number: 1, seat_number: 1)
    applications = [
      create_application(
        variant: variant, customer: customers(:cus_one), quantity: 1,
        performances: [ performance ], seat_type: "アリーナA"
      ),
      create_application(
        variant: variant, customer: customers(:cus_two), quantity: 1,
        performances: [ performance ], seat_type: "アリーナA"
      )
    ]

    described_class.call(sales_unit: sales_unit, at: draw_at(variant))

    expect(applications.map { |application| application.reload.status }.sort)
      .to eq(%w[lost won])
  end

  it "does not award applications when the venue has no seat inventory" do
    variant = create_ticket_product(code: "LOTTERY-NO-SEATS")
    performance = create_performance(
      variant: variant, code: "NO-SEATS", capacity: 2, seat_count: 0
    )
    application = create_application(
      variant: variant, customer: customers(:cus_one), quantity: 1,
      performances: [ performance ]
    )

    described_class.call(
      sales_unit: variant.product.product_plan.sales_unit,
      at: draw_at(variant)
    )

    expect(application.reload.status).to eq("lost")
  end
end
