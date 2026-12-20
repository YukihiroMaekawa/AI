# frozen_string_literal: true

require "rails_helper"

RSpec.describe PurchaseOrders::DemandForecastSuggestions do
  def create_sales_record(variant:, quantity:)
    SalesRecord.create!(
      sale_date: Date.current, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-PO-SUG-#{SecureRandom.hex(3)}",
      product_code: variant.product.code, product_name: variant.product.name,
      sales_code: variant.sales_code, sku: variant.sku, product_variant: variant,
      quantity: quantity, unit_price: 100, tax_rate: 10,
      amount_excluding_tax: quantity * 100, tax_amount: quantity * 10,
      amount_including_tax: quantity * 110
    )
  end

  it "groups shortages by default supplier and lists excluded products" do
    assigned = create_stocked_product(code: "PO-SUG-ASSIGNED", quantity: 2,
                                      default_supplier: suppliers(:sup_one))
    missing_supplier = create_stocked_product(code: "PO-SUG-NO-SUPPLIER", quantity: 0)
    no_history = create_stocked_product(code: "PO-SUG-NO-HISTORY", quantity: 0,
                                        default_supplier: suppliers(:sup_one))
    [ assigned, missing_supplier ].each do |stocked|
      create_sales_record(variant: stocked[:product_variant], quantity: 28)
    end

    result = described_class.call(period_days: 14)

    expect(result.period_days).to eq(14)
    expect(result.groups.map { |group| group.supplier }).to eq([ suppliers(:sup_one) ])
    expect(result.groups.first.rows.map { |row| row.product_variant.sku }).to eq([ "PO-SUG-ASSIGNED" ])
    expect(result.groups.first.rows.first.order_quantity).to eq(12)
    expect(result.no_history_rows.map { |row| row.product_variant.sku })
      .to include("PO-SUG-NO-HISTORY")
    expect(result.no_supplier_rows.map { |row| row.product_variant.sku })
      .to eq([ "PO-SUG-NO-SUPPLIER" ])
  end
end
