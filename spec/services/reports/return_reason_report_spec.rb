# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::ReturnReasonReport do
  def create_return(order_number:, product:, reason:, created_at:)
    order = create_packed_order(order_number: order_number, product: product,
                                quantity: 1, inspect: true)
    box = order.shipment_boxes.sole
    Shipping::BoxShipper.new(box).call
    shipment_return = ShipmentReturn.create!(shipment_box: box, return_reason: reason)
    shipment_return.update_column(:created_at, created_at)
    shipment_return
  end

  it "aggregates returns, amounts, shares and products by registration period" do
    product_a = create_stocked_product(code: "RR-REPORT-A", quantity: 10,
                                       shelf: shelves(:a001_001), price: 1000)[:product_variant]
    product_b = create_stocked_product(code: "RR-REPORT-B", quantity: 10,
                                       shelf: shelves(:a001_001), price: 2000)[:product_variant]
    create_return(order_number: "ORD-RR-REPORT-1", product: product_a,
                  reason: return_reasons(:defective),
                  created_at: Time.zone.local(2026, 12, 1))
    create_return(order_number: "ORD-RR-REPORT-2", product: product_b,
                  reason: return_reasons(:customer),
                  created_at: Time.zone.local(2026, 12, 31, 23, 59, 59))
    create_return(order_number: "ORD-RR-REPORT-3", product: product_a,
                  reason: return_reasons(:defective),
                  created_at: Time.zone.local(2026, 11, 30, 23, 59, 59))

    report = described_class.new(from: "2026-12-01", to: "2026-12-31")

    expect(report.summary.to_h).to eq(return_count: 2, amount_including_tax: 3300)
    expect(report.reason_rows.map { |row| [ row.key, row.count, row.amount_including_tax,
                                            row.share_percent ] })
      .to include([ "defective", 1, 1100, 50.0 ], [ "customer", 1, 2200, 50.0 ])
    expect(report.product_rows.map { |row| [ row.sku, row.count, row.amount_including_tax ] })
      .to eq([ [ "RR-REPORT-B", 1, 2200 ], [ "RR-REPORT-A", 1, 1100 ] ])
  end

  it "returns zero totals and no product rows when the period has no returns" do
    report = described_class.new(from: "2026-10-01", to: "2026-10-31")

    expect(report.summary.to_h).to eq(return_count: 0, amount_including_tax: 0)
    expect(report.reason_rows).to all(have_attributes(count: 0, amount_including_tax: 0,
                                                       share_percent: 0.0))
    expect(report.product_rows).to be_empty
  end

  it "includes unpriced returned products with their count and zero amount" do
    product = create_stocked_product(code: "RR-REPORT-UNPRICED", quantity: 10,
                                     shelf: shelves(:a001_001))[:product_variant]
    create_return(order_number: "ORD-RR-REPORT-UNPRICED", product: product,
                  reason: return_reasons(:defective),
                  created_at: Time.zone.local(2026, 12, 1))

    report = described_class.new(from: "2026-12-01", to: "2026-12-31")

    expect(report.product_rows).to contain_exactly(
      have_attributes(sku: "RR-REPORT-UNPRICED", count: 1, amount_including_tax: 0)
    )
  end
end
