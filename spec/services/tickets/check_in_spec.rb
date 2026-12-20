# frozen_string_literal: true

require "rails_helper"

RSpec.describe Tickets::CheckIn do
  it "records a QR ticket once" do
    ticket = create_ticket_product(code: "CHECK-IN-ONCE")
    order = create_order_with_line(order_number: "ORD-CHECK-IN-ONCE",
                                   product: ticket, quantity: 1)
    Orders::TicketIssuer.new(order).call
    issuance = order.ticket_issuances.first

    expect(described_class.call(ticket_code: issuance.ticket_code)).to eq(issuance)
    expect(issuance.reload).to be_checked_in
    expect { described_class.call(ticket_code: issuance.ticket_code) }
      .to raise_error(described_class::AlreadyCheckedIn)
  end

  it "rejects unknown and non-QR ticket codes" do
    expect { described_class.call(ticket_code: "unknown") }
      .to raise_error(described_class::InvalidCode)

    ticket = create_ticket_product(code: "CHECK-IN-CONVENIENCE",
                                  ticket_issuance_method: "convenience_store")
    order = create_order_with_line(order_number: "ORD-CHECK-IN-CONV",
                                   product: ticket, quantity: 1)
    Orders::TicketIssuer.new(order).call

    expect {
      described_class.call(ticket_code: order.ticket_issuances.first.ticket_code)
    }.to raise_error(described_class::InvalidCode)
  end
end
