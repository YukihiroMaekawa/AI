# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock days reports" do
  it "index shows the report with the default period" do
    get stock_days_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("stock_days_reports/index")
    expect(inertia_props.fetch("period_days")).to eq(30)
    expect(inertia_prop_values("rows", "sku")).to include(product_variants(:one).sku)
  end

  it "index switches the period" do
    # 60日前に9個出荷した実績は、30日集計では対象外・90日集計では対象になる
    order = create_packed_order(order_number: "ORD-SD-REQ", product: products(:one),
                                quantity: 9, inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.update!(shipped_at: 60.days.ago)

    get stock_days_report_path, params: { period_days: 30 }
    row = inertia_props.fetch("rows").find { |entry| entry["sku"] == product_variants(:one).sku }
    expect(row.fetch("net_shipped_quantity")).to eq(0)

    get stock_days_report_path, params: { period_days: 90 }
    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("period_days")).to eq(90)
    row = inertia_props.fetch("rows").find { |entry| entry["sku"] == product_variants(:one).sku }
    expect(row.fetch("net_shipped_quantity")).to eq(9)
    expect(row.fetch("daily_shipment_quantity")).to eq(0.1)
  end

  it "export downloads a CSV with all products" do
    get export_stock_days_report_path, params: { period_days: 90 }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    lines = response.body.lines
    expect(lines.first).to include("sku,product_name,color,size,period_days")
    expect(response.body).to include("#{product_variants(:one).sku},#{products(:one).name},,,90")
    expect(response.body).to include("実績なし")
  end

  it "records audit logs for viewing and CSV export" do
    get stock_days_report_path
    get export_stock_days_report_path

    actions = AuditLog.where(feature: "stock_days_reports").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
