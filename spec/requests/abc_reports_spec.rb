# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ABC reports" do
  it "index shows the report with the default period of 90 days" do
    get abc_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("abc_reports/index")
    expect(inertia_props.fetch("period_days")).to eq(90)
    expect(inertia_props.fetch("a_limit_percent")).to eq(Reports::AbcAnalysis::A_LIMIT_PERCENT)
    expect(inertia_props.fetch("b_limit_percent")).to eq(Reports::AbcAnalysis::B_LIMIT_PERCENT)
    expect(inertia_prop_values("rows", "sku")).to include(product_variants(:one).sku)
  end

  it "index switches the period and reflects classification and suggestion" do
    order = create_packed_order(order_number: "ORD-ABC-REQ", product: products(:one),
                                quantity: 9, inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.update!(shipped_at: 60.days.ago)

    get abc_report_path, params: { period_days: 30 }
    row = inertia_props.fetch("rows").find { |entry| entry["sku"] == product_variants(:one).sku }
    expect(row.fetch("net_shipped_quantity")).to eq(0)
    expect(row.fetch("no_history")).to be(true)

    get abc_report_path, params: { period_days: 90 }
    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("period_days")).to eq(90)
    row = inertia_props.fetch("rows").find { |entry| entry["sku"] == product_variants(:one).sku }
    expect(row.fetch("net_shipped_quantity")).to eq(9)
    expect(row.fetch("classification")).to eq("A")
    expect(row.fetch("storages")).to be_present
  end

  it "export downloads a CSV with all products" do
    get export_abc_report_path, params: { period_days: 90 }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    lines = response.body.lines
    expect(lines.first).to include("sku,product_name,color,size,period_days,classification")
    expect(response.body).to include("#{product_variants(:one).sku},#{products(:one).name},,,90,C")
  end

  it "records audit logs for viewing and CSV export" do
    get abc_report_path
    get export_abc_report_path

    actions = AuditLog.where(feature: "abc_reports").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
