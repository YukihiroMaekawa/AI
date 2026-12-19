# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::WeeklyReportMetrics do
  let(:period_start) { Date.new(2026, 12, 7) }
  let(:period_end) { Date.new(2026, 12, 13) }
  let(:generated_at) { Time.zone.local(2026, 12, 14, 8, 0, 0) }

  def create_sales_record(variant:, sale_date:, kind:, quantity:, amount:)
    SalesRecord.create!(
      sale_date: sale_date, kind: kind, customer: customers(:cus_one),
      order_number: "ORD-WEEKLY", product_variant: variant,
      product_code: variant.product_code, product_name: variant.product_name,
      sales_code: variant.sales_code, sku: variant.sku,
      quantity: quantity, unit_price: 1000, tax_rate: 10,
      amount_excluding_tax: (amount / 1.1).round,
      tax_amount: amount - (amount / 1.1).round,
      amount_including_tax: amount
    )
  end

  it "aggregates sales, inventory and inquiries without personal details" do
    stocked = create_stocked_product(code: "WEEKLY-1", quantity: 3,
                                     allocated_quantity: 1, low_stock_threshold: 5)
    variant = stocked[:product_variant]
    stocked[:stock].update!(expiry_date: Date.new(2026, 12, 20))
    expired_shelf = Shelf.create!(location: stocked[:location], code: "EXP",
                                  name: "期限切れ棚")
    Stock.create!(product_variant: variant, shelf: expired_shelf, quantity: 2,
                  expiry_date: Date.new(2026, 12, 10))

    create_sales_record(variant: variant, sale_date: Date.new(2026, 12, 8),
                        kind: "sale", quantity: 2, amount: 2200)
    create_sales_record(variant: variant, sale_date: Date.new(2026, 12, 9),
                        kind: "return", quantity: -1, amount: -1100)
    create_sales_record(variant: variant, sale_date: Date.new(2026, 12, 1),
                        kind: "sale", quantity: 1, amount: 1100)

    StockMovement.create!(
      product_variant: variant, shelf: stocked[:shelf], sku: variant.sku,
      product_label: variant.label, shelf_label: "テスト棚",
      kind: "inbound", quantity_delta: 10, quantity_after: 13,
      created_at: Time.zone.local(2026, 12, 8, 10, 0, 0)
    )
    StockMovement.create!(
      product_variant: variant, shelf: stocked[:shelf], sku: variant.sku,
      product_label: variant.label, shelf_label: "テスト棚",
      kind: "shipment", quantity_delta: -3, quantity_after: 10,
      created_at: Time.zone.local(2026, 12, 9, 10, 0, 0)
    )

    Inquiry.create!(
      subject: "秘密の件名", customer_name: "秘密の顧客名", category: "delivery",
      status: "completed",
      created_at: Time.zone.local(2026, 12, 8, 9, 0, 0),
      completed_at: Time.zone.local(2026, 12, 8, 11, 0, 0)
    )
    Inquiry.create!(
      subject: "古い未対応", customer_name: "別の顧客名", category: "product",
      status: "unhandled", created_at: Time.zone.local(2026, 12, 1, 9, 0, 0)
    )

    metrics = described_class.call(period_start: period_start, period_end: period_end,
                                   generated_at: generated_at)

    expect(metrics.dig("sales", "amount_including_tax")).to eq(1100)
    expect(metrics.dig("sales", "previous_amount_including_tax")).to eq(1100)
    expect(metrics.dig("sales", "amount_change_percent")).to eq(0.0)
    expect(metrics.dig("sales", "top_products", 0, "sales_code")).to eq("WEEKLY-1")
    expect(metrics.dig("inventory", "total_quantity")).to eq(40)
    expect(metrics.dig("inventory", "allocated_quantity")).to eq(1)
    expect(metrics.dig("inventory", "expired_quantity")).to eq(2)
    expect(metrics.dig("inventory", "allocatable_quantity")).to eq(37)
    expect(metrics.dig("inventory", "low_stock_count")).to eq(1)
    expect(metrics.dig("inventory", "expiry_alert_lot_count")).to eq(2)
    expect(metrics.dig("inventory", "expired_lot_count")).to eq(1)
    expect(metrics.dig("inventory", "movements", "inbound", "quantity_delta")).to eq(10)
    expect(metrics.dig("inventory", "movements", "shipment", "quantity_delta")).to eq(-3)
    expect(metrics.dig("inquiries", "received_count")).to eq(1)
    expect(metrics.dig("inquiries", "completed_count")).to eq(1)
    expect(metrics.dig("inquiries", "average_completion_hours")).to eq(2.0)
    expect(metrics.dig("inquiries", "stale_unhandled_count")).to eq(1)
    expect(JSON.generate(metrics)).not_to include("秘密の顧客名", "秘密の件名")
  end
end
