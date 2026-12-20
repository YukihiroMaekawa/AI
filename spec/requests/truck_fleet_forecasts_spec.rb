# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Truck fleet forecasts" do
  let(:source) { warehouses(:main) }
  let(:target) { warehouses(:sub) }
  let(:area) do
    Area.create!(
      name: "東京東部",
      area_components_attributes: [ { prefecture: "東京都", municipality: "千代田区" } ]
    )
  end
  let(:truck) do
    Truck.create!(
      vehicle_number: "FLEET-REQUEST-TRUCK",
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: 200,
      warehouse: source,
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
  end

  before do
    WarehouseArea.create!(warehouse: target, area: area)
    variant = create_product(code: "FLEET-REQUEST", packaging_size: 100, volume_rate: 100)
    order = create_order_with_line(
      order_number: "ORD-FLEET-REQUEST",
      product: variant,
      quantity: 28,
      warehouse: target,
      recipient_address: "東京都千代田区1-1-1"
    )
    SalesRecord.create!(
      sale_date: Date.current - 1,
      kind: "sale",
      customer: customers(:cus_one),
      order: order,
      order_line: order.order_lines.first,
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
  end

  it "renders forecasts by area and warehouse for the selected period" do
    truck

    get truck_fleet_forecast_path, params: { period_days: 14 }

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("truck_fleet_forecasts/index")
    expect(inertia_props.fetch("period_days")).to eq(14)
    expect(inertia_props.fetch("areas")).to include(
      a_hash_including(
        "area_name" => "東京東部",
        "warehouse_label" => target.label,
        "forecast_orders" => 0.5,
        "boxes_by_size" => { "100" => 14 },
        "required_trucks" => 1,
        "shortage" => 1
      )
    )
  end

  it "applies a reviewed transfer and records it in the screen audit feature" do
    truck

    post transfer_truck_fleet_forecast_path,
         params: { truck_id: truck.id, target_warehouse_id: target.id, period_days: 7 }

    expect(response).to redirect_to(truck_fleet_forecast_path(period_days: 7))
    expect(truck.reload.warehouse_id).to eq(target.id)
    expect(AuditLog.where(feature: "truck_fleet_forecasts", action: "transfer")).to exist
  end

  it "rejects a transfer that is no longer proposed" do
    truck.update!(status: "maintenance")

    post transfer_truck_fleet_forecast_path,
         params: { truck_id: truck.id, target_warehouse_id: target.id, period_days: 7 }

    expect(response).to redirect_to(truck_fleet_forecast_path(period_days: 7))
    expect(flash[:alert]).to include("過不足の提案が変わりました")
    expect(truck.reload.warehouse_id).to eq(source.id)
  end
end
