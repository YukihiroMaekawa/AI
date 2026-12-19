# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Demand forecast reports" do
  def create_sales_record(variant:, quantity:, date: Time.zone.today)
    SalesRecord.create!(
      sale_date: date, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-DF-REQ-#{SecureRandom.hex(3)}",
      product_code: variant.product.code, product_name: variant.product.name,
      sales_code: variant.sales_code, sku: variant.sku, product_variant: variant,
      quantity: quantity, unit_price: 100, tax_rate: 10,
      amount_excluding_tax: quantity * 100, tax_amount: quantity * 10,
      amount_including_tax: quantity * 110
    )
  end

  it "shows the forecast and supports period and shortage filters" do
    stocked = create_stocked_product(code: "DF-REQUEST", quantity: 2)
    create_sales_record(variant: stocked[:product_variant], quantity: 28)

    get demand_forecast_report_path, params: { period_days: 14 }

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("demand_forecast_reports/index")
    expect(inertia_props.fetch("period_days")).to eq(14)
    row = inertia_props.fetch("rows").find { |entry| entry["sku"] == "DF-REQUEST" }
    expect(row.fetch("forecast_demand")).to eq(14.0)
    expect(row.fetch("allocatable_stock")).to eq(2)
    expect(row.fetch("shortage")).to be(true)
    expect(row.fetch("order_quantity")).to eq(12)
    expect(row.fetch("weekly_history").size).to eq(4)
    expect(inertia_props.fetch("shortage_filter_label"))
      .to eq("不足が見込まれる商品だけ表示")

    get demand_forecast_report_path, params: { shortage_only: "true" }
    expect(inertia_prop_values("rows", "sku")).to include("DF-REQUEST")
  end

  it "exports the forecast and records audit logs for viewing and export" do
    stocked = create_stocked_product(code: "DF-EXPORT", quantity: 10)
    create_sales_record(variant: stocked[:product_variant], quantity: 28)

    get export_demand_forecast_report_path, params: { period_days: 7 }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    expect(response.body.lines.first).to include("sku,product_name,color,size,period_days")
    expect(response.body).to include("DF-EXPORT")

    get demand_forecast_report_path
    expect(AuditLog.where(feature: "demand_forecast_reports").pluck(:action))
      .to include("index", "export")
  end
end
