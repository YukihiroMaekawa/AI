# frozen_string_literal: true

require "rails_helper"

RSpec.describe DemandForecastSerializer do
  let(:product_variant) do
    instance_double(ProductVariant, sku: "DF-001", product_name: "Forecast item",
                                    color: "Blue", size: "M")
  end

  it "serializes forecast values and daily and weekly history" do
    row = Reports::DemandForecast::Row.new(
      product_variant: product_variant, current_stock: 8, allocatable_stock: 6,
      sales_quantity: 28, daily_average: 1.0, forecast_demand: 7.0,
      shortage: true, status: "shortage", order_quantity: 1,
      daily_history: [
        Reports::DemandForecast::Day.new(date: Date.new(2026, 12, 1), quantity: 4)
      ],
      weekly_history: [ Reports::DemandForecast::Week.new(label: "12/1〜12/7", quantity: 28) ]
    )

    expect(described_class.row(row)).to eq(
      sku: "DF-001", product_name: "Forecast item", color: "Blue", size: "M",
      current_stock: 8, allocatable_stock: 6, sales_quantity: 28,
      daily_average: 1.0, forecast_demand: 7.0, shortage: true,
      shortage_label: "不足見込み", shortage_color: "red", order_quantity: 1,
      has_history: true,
      daily_history: [ { date: "2026-12-01", quantity: 4 } ],
      weekly_history: [ { label: "12/1〜12/7", quantity: 28 } ]
    )
  end

  it "hides sales and order quantities when there is no history" do
    row = Reports::DemandForecast::Row.new(
      product_variant: product_variant, current_stock: 8, allocatable_stock: 6,
      sales_quantity: 0, daily_average: nil, forecast_demand: nil,
      shortage: false, status: "no_history", order_quantity: 0,
      daily_history: [], weekly_history: []
    )

    serialized = described_class.row(row)

    expect(serialized[:sales_quantity]).to be_nil
    expect(serialized[:order_quantity]).to be_nil
    expect(serialized[:has_history]).to be(false)
  end
end
