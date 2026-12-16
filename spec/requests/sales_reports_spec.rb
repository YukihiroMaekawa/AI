# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sales reports" do
  before do
    SalesRecord.create!(
      sale_date: Time.zone.today, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-SR-REQ", product_code: "SKU-001", product_name: "商品A", sales_code: "SKU-001", sku: "SKU-001",
      quantity: 2, unit_price: 1000, tax_rate: 10,
      amount_excluding_tax: 2000, tax_amount: 200, amount_including_tax: 2200
    )
  end

  it "index shows the current month by period by default" do
    get sales_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("sales_reports/index")
    expect(inertia_props.fetch("group_by")).to eq("period")
    expect(inertia_props.fetch("group_label")).to eq("期間別")
    expect(inertia_props.fetch("show_granularity")).to be(true)
    expect(inertia_props.fetch("total").fetch("amount_including_tax")).to eq(2200)
    expect(inertia_props.fetch("rows").size).to eq(1)
  end

  it "index switches grouping to sales code and customer" do
    get sales_report_path, params: { group_by: "product" }
    expect(inertia_props.fetch("group_label")).to eq("販売用商品CD別")
    expect(inertia_props.fetch("show_granularity")).to be(false)
    expect(inertia_prop_values("rows", "key")).to eq(%w[SKU-001])

    get sales_report_path, params: { group_by: "customer" }
    expect(inertia_prop_values("rows", "key")).to eq(%w[CUS-001])
  end

  it "export downloads a CSV with rows and total" do
    get export_sales_report_path, params: { group_by: "product" }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    lines = response.body.lines
    expect(lines.first).to include("period_from,period_to,group_by,granularity")
    expect(response.body).to include("product,day,SKU-001,商品A,SKU-001,2,2200,0,2000,200,2200")
    expect(response.body).to include("total,合計")
  end

  it "records audit logs for viewing and CSV export" do
    get sales_report_path
    get export_sales_report_path

    actions = AuditLog.where(feature: "sales").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
