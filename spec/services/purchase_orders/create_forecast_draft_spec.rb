# frozen_string_literal: true

require "rails_helper"

RSpec.describe PurchaseOrders::CreateForecastDraft do
  it "recalculates the recommendation and saves a draft purchase order" do
    stocked = create_stocked_product(code: "PO-DRAFT-FORECAST", quantity: 0,
                                     default_supplier: suppliers(:sup_one), price: 1250, tax_rate: 8)
    SalesRecord.create!(
      sale_date: Date.current, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-PO-DRAFT-#{SecureRandom.hex(3)}",
      product_code: stocked[:product_variant].product.code,
      product_name: stocked[:product_variant].product.name,
      sales_code: stocked[:product_variant].sales_code, sku: stocked[:product_variant].sku,
      product_variant: stocked[:product_variant], quantity: 28, unit_price: 100, tax_rate: 10,
      amount_excluding_tax: 2800, tax_amount: 280, amount_including_tax: 3080
    )

    purchase_order = described_class.call(
      supplier_id: suppliers(:sup_one).id,
      warehouse_id: warehouses(:main).id,
      period_days: 14
    )

    expect(purchase_order).to be_draft
    expect(purchase_order.supplier).to eq(suppliers(:sup_one))
    expect(purchase_order.warehouse).to eq(warehouses(:main))
    expect(purchase_order.order_date).to eq(Date.current)
    expect(purchase_order.desired_delivery_date).to eq(Date.current + 7)
    expect(purchase_order.purchase_order_lines.map do |line|
      [ line.product_variant, line.quantity, line.unit_price, line.tax_rate ]
    end).to eq([ [ stocked[:product_variant], 14, 1250, 8 ] ])
  end

  it "does not create a draft for an ineligible supplier or warehouse" do
    expect(described_class.call(
      supplier_id: suppliers(:sup_two).id,
      warehouse_id: warehouses(:main).id,
      period_days: 7
    )).to be_nil

    stocked = create_stocked_product(code: "PO-DRAFT-NO-WAREHOUSE", quantity: 0,
                                    default_supplier: suppliers(:sup_one))
    SalesRecord.create!(
      sale_date: Date.current, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-PO-DRAFT-NO-WH-#{SecureRandom.hex(3)}",
      product_code: stocked[:product_variant].product.code,
      product_name: stocked[:product_variant].product.name,
      sales_code: stocked[:product_variant].sales_code, sku: stocked[:product_variant].sku,
      product_variant: stocked[:product_variant], quantity: 28, unit_price: 100, tax_rate: 10,
      amount_excluding_tax: 2800, tax_amount: 280, amount_including_tax: 3080
    )

    expect(described_class.call(
      supplier_id: suppliers(:sup_one).id,
      warehouse_id: -1,
      period_days: 7
    )).to be_nil
  end
end
