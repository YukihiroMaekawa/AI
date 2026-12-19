# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::DemandForecast do
  def create_sales_record(variant:, date:, quantity:)
    SalesRecord.create!(
      sale_date: date, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-DF-#{SecureRandom.hex(3)}", product_code: variant.product.code,
      product_name: variant.product.name, sales_code: variant.sales_code, sku: variant.sku,
      product_variant: variant, quantity: quantity, unit_price: 100, tax_rate: 10,
      amount_excluding_tax: quantity * 100, tax_amount: quantity * 10,
      amount_including_tax: quantity * 110
    )
  end

  it "forecasts from the previous 28 days and exposes daily and weekly history" do
    today = Date.new(2026, 12, 19)
    stocked = create_stocked_product(code: "DF-HISTORY", quantity: 5)
    create_sales_record(variant: stocked[:product_variant], date: today - 27, quantity: 7)
    create_sales_record(variant: stocked[:product_variant], date: today - 1, quantity: 21)
    create_sales_record(variant: stocked[:product_variant], date: today - 28, quantity: 100)
    create_sales_record(variant: stocked[:product_variant], date: today + 1, quantity: 100)

    row = described_class.new(period_days: 14, today: today).rows.find do |entry|
      entry.product_variant == stocked[:product_variant]
    end

    expect(row.sales_quantity).to eq(28)
    expect(row.current_stock).to eq(5)
    expect(row.allocatable_stock).to eq(5)
    expect(row.daily_average).to eq(1.0)
    expect(row.forecast_demand).to eq(14.0)
    expect(row.shortage).to be(true)
    expect(row.order_quantity).to eq(9)
    expect(row.daily_history.size).to eq(28)
    expect(row.daily_history.first.quantity).to eq(7)
    expect(row.daily_history[-2].quantity).to eq(21)
    expect(row.daily_history.last.quantity).to eq(0)
    expect(row.weekly_history.map(&:quantity)).to eq([ 7, 0, 0, 21 ])
  end

  it "excludes allocated and expired inventory from forecast coverage" do
    today = Date.current
    reserved = create_stocked_product(code: "DF-RESERVED", quantity: 7, allocated_quantity: 7)
    expired = create_stocked_product(code: "DF-EXPIRED", quantity: 7)
    expired[:stock].update!(expiry_date: today - 1)
    [ reserved, expired ].each do |stocked|
      create_sales_record(variant: stocked[:product_variant], date: today - 1, quantity: 28)
    end

    rows = described_class.new(period_days: 7, today: today).rows
    [ reserved, expired ].each do |stocked|
      row = rows.find { |entry| entry.product_variant == stocked[:product_variant] }
      expect(row.current_stock).to eq(7)
      expect(row.allocatable_stock).to eq(0)
      expect(row.shortage).to be(true)
      expect(row.order_quantity).to eq(7)
    end
  end

  it "uses all supported forecast periods and does not forecast products without sales" do
    today = Date.new(2026, 12, 19)
    stocked = create_stocked_product(code: "DF-PERIODS", quantity: 4)
    no_history = create_stocked_product(code: "DF-NONE", quantity: 0)
    create_sales_record(variant: stocked[:product_variant], date: today - 1, quantity: 28)

    [ [ 7, 7.0 ], [ 14, 14.0 ], [ 30, 30.0 ] ].each do |period, forecast|
      rows = described_class.new(period_days: period, today: today).rows
      row = rows.find { |entry| entry.product_variant == stocked[:product_variant] }
      expect(row.forecast_demand).to eq(forecast)
      expect(row.shortage).to be(true)
      expect(row.order_quantity).to eq(forecast.ceil - 4)
    end

    row = described_class.new(period_days: 7, today: today).rows.find do |entry|
      entry.product_variant == no_history[:product_variant]
    end
    expect(row.has_history?).to be(false)
    expect(row.forecast_demand).to be_nil
    expect(row.shortage).to be(false)
    expect(row.order_quantity).to eq(0)
    expect(row.shortage_label).to eq("実績なし")
  end

  it "treats inventory equal to projected demand as sufficient and filters shortages" do
    today = Date.new(2026, 12, 19)
    stocked = create_stocked_product(code: "DF-SUFFICIENT", quantity: 7)
    create_sales_record(variant: stocked[:product_variant], date: today - 1, quantity: 28)

    report = described_class.new(period_days: 7, today: today)
    row = report.rows.find { |entry| entry.product_variant == stocked[:product_variant] }
    expect(row.shortage).to be(false)
    expect(row.order_quantity).to eq(0)
    expect(row.shortage_label).to eq("充足")
    shortage_rows = described_class.new(period_days: 7, shortage_only: true, today: today).rows
    expect(shortage_rows.map { |entry| entry.product_variant.id })
      .not_to include(stocked[:product_variant].id)
  end

  it "normalizes invalid filters to the defaults" do
    report = described_class.new(period_days: 45, shortage_only: "invalid")

    expect(report.period_days).to eq(7)
    expect(report.shortage_only).to be(false)
  end
end
