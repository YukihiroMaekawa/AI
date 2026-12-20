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
    expect(SalesRecord.where(order: order, kind: "sale").count).to eq(2)
    expect {
      described_class.new(order).call
    }.not_to change { SalesRecord.where(order: order, kind: "sale").count }
  end
end
