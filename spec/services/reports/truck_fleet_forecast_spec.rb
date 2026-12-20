# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::TruckFleetForecast do
  def create_truck(vehicle_number:, warehouse:, capacity: 200)
    Truck.create!(
      vehicle_number: vehicle_number,
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: capacity,
      warehouse: warehouse,
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
  end

  def add_area_demand(area:, warehouse:, today:)
    variant = create_product(code: "FLEET-FORECAST", packaging_size: 100, volume_rate: 100)
    order = create_order_with_line(
      order_number: "ORD-FLEET-FORECAST",
      product: variant,
      quantity: 28,
      warehouse: warehouse,
      recipient_address: "東京都千代田区1-1-1"
    )
    line = order.order_lines.first
    SalesRecord.create!(
      sale_date: today - 1,
      kind: "sale",
      customer: customers(:cus_one),
      order: order,
      order_line: line,
      product_variant: variant,
      order_number: order.order_number,
      product_code: variant.product.code,
      product_name: variant.product.name,
      sales_code: variant.sales_code,
      sku: variant.sku,
      quantity: 28,
      unit_price: 100,
      tax_rate: 10,
      amount_excluding_tax: 2800,
      tax_amount: 280,
      amount_including_tax: 3080
    )
    area
  end

  it "forecasts area orders and package-size loads, then proposes surplus trucks" do
    today = Date.new(2026, 12, 19)
    source = warehouses(:main)
    target = warehouses(:sub)
    area = Area.create!(
      name: "東京東部",
      area_components_attributes: [ { prefecture: "東京都", municipality: "千代田区" } ]
    )
    WarehouseArea.create!(warehouse: target, area: area)
    add_area_demand(area:, warehouse: target, today:)
    create_truck(vehicle_number: "FLEET-SOURCE-1", warehouse: source)
    create_truck(vehicle_number: "FLEET-SOURCE-2", warehouse: source)

    report = described_class.call(period_days: 7, today:)

    expect(report.areas).to contain_exactly(
      an_object_having_attributes(
        area_name: "東京東部",
        warehouse_label: target.label,
        forecast_orders: 0.3,
        boxes_by_size: { 100 => 7 },
        daily_load: 100.0,
        required_trucks: 1,
        active_trucks: 0,
        shortage: 1,
        surplus: 0
      )
    )
    expect(report.warehouses.find { |row| row.warehouse_id == source.id })
      .to have_attributes(active_trucks: 2, required_trucks: 0, surplus: 2, shortage: 0)
    expect(report.warehouses.find { |row| row.warehouse_id == target.id })
      .to have_attributes(active_trucks: 0, required_trucks: 1, shortage: 1, surplus: 0)
    expect(report.transfers.map(&:vehicle_number)).to eq([ "FLEET-SOURCE-1" ])
  end

  it "leaves truck requirements unset until a fleet capacity is configured" do
    report = described_class.call(period_days: 7)

    expect(report.warehouses).to all(have_attributes(required_trucks: nil, shortage: nil, surplus: nil))
    expect(report.transfers).to be_empty
  end
end
