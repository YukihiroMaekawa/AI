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
end
