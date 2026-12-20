# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ticket check-ins" do
  it "checks in a ticket, audits the change, and counts attendance by performance" do
    ticket = create_ticket_product(code: "CHECK-IN-PERFORMANCE", ticket_type: "S席")
    other_ticket = create_ticket_product(code: "CHECK-IN-EMPTY")
    order = create_order_with_line(
      order_number: "ORD-CHECK-IN-PERFORMANCE", product: ticket, quantity: 2
    )
    Orders::TicketIssuer.new(order).call
    issuance = order.ticket_issuances.first

    expect {
      post check_in_ticket_check_ins_path, params: { ticket_code: issuance.ticket_code }
    }.to change { issuance.reload.checked_in_at }.from(nil)
    expect(response).to redirect_to(ticket_check_ins_path)
    audit_log = AuditLog.where(subject_type: "TicketIssuance", subject_id: issuance.id)
                        .order(:id).last
    expect(audit_log).to have_attributes(feature: "ticket_check_ins", action: "check_in")
    expect(audit_log.field_changes).to include("checked_in_at")
    expect(audit_log.field_changes.values.flatten).not_to include(issuance.ticket_code)

    get ticket_check_ins_path

    expect(inertia_component).to eq("ticket_check_ins/index")
    performances = inertia_props.fetch("performances").index_by { |row| row.fetch("product_code") }
    expect(performances.fetch(ticket.product.code)).to include(
      "product_name" => ticket.product.name,
      "venue_name" => ticket.product.venue.name,
      "checked_in_count" => 1
    )
    expect(performances.fetch(other_ticket.product.code)).to include("checked_in_count" => 0)
  end

  it "does not allow a ticket to be checked in twice" do
    ticket = create_ticket_product(code: "CHECK-IN-DUPLICATE")
    order = create_order_with_line(order_number: "ORD-CHECK-IN-DUPLICATE",
                                   product: ticket, quantity: 1)
    Orders::TicketIssuer.new(order).call
    issuance = order.ticket_issuances.first
    post check_in_ticket_check_ins_path, params: { ticket_code: issuance.ticket_code }
    checked_in_at = issuance.reload.checked_in_at

    expect {
      post check_in_ticket_check_ins_path, params: { ticket_code: issuance.ticket_code }
    }.not_to change { issuance.reload.checked_in_at }
    expect(issuance.reload.checked_in_at).to eq(checked_in_at)
    follow_redirect!
    expect(inertia_flash).to include("alert" => "このチケットは入場済みです")
    expect(AuditLog.where(feature: "ticket_check_ins", action: "check_in").order(:id).last.result)
      .to eq("failure")
  end

  it "rejects an invalid code and requires update permission to check in" do
    post check_in_ticket_check_ins_path, params: { ticket_code: "invalid" }
    follow_redirect!
    expect(inertia_flash).to include("alert" => "有効なQRコードではありません")
    expect(AuditLog.where(feature: "ticket_check_ins", action: "check_in").order(:id).last.result)
      .to eq("failure")

    sign_in_as(create_user_with_screens(
      %w[ticket_check_ins], email: "check-in-reader@example.com", operations: %w[read]
    ))
    get ticket_check_ins_path
    expect(response).to have_http_status(:success)
    post check_in_ticket_check_ins_path, params: { ticket_code: "invalid" }
    expect(response).to have_http_status(:forbidden)
  end
end
