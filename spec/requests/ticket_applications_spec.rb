# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ticket applications" do
  it "accepts an application, draws it, confirms payment and audits each step" do
    sign_in_as(create_admin_user)
    variant = create_ticket_product(code: "APPLICATION-REQUEST")
    sales_unit = variant.product.product_plan.sales_unit
    performance = Performance.create!(
      tour: sales_unit.tour, venue: variant.product.venue, code: "REQUEST",
      starts_at: 10.days.from_now, ticket_capacity: 4
    )

    expect {
      post ticket_applications_path, params: {
        ticket_application: {
          sales_unit_id: sales_unit.id,
          customer_id: customers(:cus_one).id,
          quantity: 2,
          choices: [
            { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
          ]
        }
      }
    }.to change(TicketApplication, :count).by(1)
    expect(response).to redirect_to(ticket_applications_path)
    application = TicketApplication.last
    expect(application.status).to eq("applying")

    travel_to(sales_unit.draw_at + 1.minute) do
      post draw_ticket_applications_path, params: { sales_unit_id: sales_unit.id }
      expect(response).to redirect_to(ticket_applications_path)
      expect(application.reload.status).to eq("won")
      expect(AuditLog.where(feature: "ticket_applications", action: "draw")).to exist

      post confirm_payment_ticket_application_path(application),
           params: { payment_method: "bank_transfer" }
    end

    expect(response).to redirect_to(ticket_applications_path)
    expect(application.reload.status).to eq("paid")
    expect(application.order.order_payment.amount).to eq(application.order.total_amount)
    expect(AuditLog.where(feature: "ticket_applications", action: "confirm_payment")).to exist
  end

  it "requires update permission for a manual draw" do
    sign_in_as(create_user_with_screens(
      %w[ticket_applications], email: "ticket-applications-reader@example.com",
      operations: %w[read]
    ))

    post draw_ticket_applications_path, params: { sales_unit_id: -1 }

    expect(response).to have_http_status(:forbidden)
  end

  it "accepts ranked choices in a flat JSON application request" do
    sign_in_as(create_admin_user)
    variant = create_ticket_product(code: "APPLICATION-JSON")
    sales_unit = variant.product.product_plan.sales_unit
    performance = Performance.create!(
      tour: sales_unit.tour, venue: variant.product.venue, code: "JSON",
      starts_at: 10.days.from_now, ticket_capacity: 4
    )

    expect {
      post ticket_applications_path, params: {
        sales_unit_id: sales_unit.id,
        customer_id: customers(:cus_one).id,
        quantity: 2,
        choices: [
          { performance_id: performance.id, product_variant_id: variant.id, priority: 1 }
        ]
      }, as: :json
    }.to change(TicketApplication, :count).by(1)

    expect(TicketApplication.last.application_choices.pluck(:performance_id, :priority))
      .to eq([ [ performance.id, 1 ] ])
  end
end
