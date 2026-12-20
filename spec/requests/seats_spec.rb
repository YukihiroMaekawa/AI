# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Seats" do
  it "creates venue seats and prevents duplicate positions" do
    sign_in_as(create_admin_user)
    venue = venues(:tokyo_dome)

    expect {
      post seats_path, params: {
        seat: { venue_id: venue.id, seat_type: "アリーナA", row_number: 1, seat_number: 1 }
      }
    }.to change(Seat, :count).by(1)
    expect(response).to redirect_to(seats_path)
    expect(Seat.search(code: "1列1番")).to include(Seat.last)

    expect {
      post seats_path, params: {
        seat: { venue_id: venue.id, seat_type: "アリーナA", row_number: 1, seat_number: 1 }
      }
    }.not_to change(Seat, :count)
    expect(response).to redirect_to(new_seat_path)
  end

  it "requires the seat screen's create permission" do
    sign_in_as(create_user_with_screens(
      %w[seats], email: "seat-reader@example.com", operations: %w[read]
    ))

    post seats_path, params: {
      seat: { venue_id: venues(:tokyo_dome).id, seat_type: "アリーナA",
              row_number: 1, seat_number: 1 }
    }

    expect(response).to have_http_status(:forbidden)
  end

  it "prevents changing or deleting seats while winners still need issuance" do
    variant = create_ticket_product(code: "SEAT-LOCK")
    sales_unit = variant.product.product_plan.sales_unit
    performance = Performance.create!(
      tour: sales_unit.tour, venue: variant.product.venue, code: "SEAT-LOCK",
      starts_at: 10.days.from_now, ticket_capacity: 1
    )
    seat = Seat.create!(
      venue: performance.venue, seat_type: "アリーナA", row_number: 1, seat_number: 1
    )
    application = TicketApplications::Create.call(
      sales_unit: sales_unit, customer: customers(:cus_one), quantity: 1,
      choices: [
        { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
      ]
    )
    TicketLotteries::Draw.call(sales_unit: sales_unit, at: sales_unit.draw_at + 1.minute)

    expect(application.reload.status).to eq("won")
    expect(seat.update(row_number: 2)).to be(false)
    expect(seat.destroy).to be(false)
  end
end
