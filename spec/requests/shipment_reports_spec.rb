# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Shipment reports" do
  let(:today) { Time.zone.today }

  def record_sale(order, amount:, sale_date: today)
    SalesRecord.create!(
      sale_date: sale_date, kind: "sale", customer: order.customer, order: order,
      order_number: order.order_number, product_code: "SKU-001", product_name: "商品A",
      sales_code: "SKU-001", sku: "SKU-001", quantity: 1, unit_price: amount, tax_rate: 10,
      amount_excluding_tax: amount, tax_amount: 0, amount_including_tax: amount
    )
  end

  before do
    list = [ orders(:ord_001), orders(:ord_002), orders(:ord_003) ]
    list[0].update_columns(carrier: "sagawa")
    list[1].update_columns(carrier: nil)
    list[2].update_columns(carrier: nil)
    record_sale(list[0], amount: 1000)
    record_sale(list[1], amount: 2000)
    record_sale(list[2], amount: 3000)
    record_sale(list[2], amount: 500)
  end

  it "index aggregates count and amount by day and carrier" do
    get shipment_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("shipment_reports/index")
    expect(inertia_prop_values("rows", "carrier")).to eq(%w[yamato sagawa])
    expect(inertia_prop_values("rows", "order_count")).to eq([ 2, 1 ])
    expect(inertia_prop_values("rows", "amount_including_tax")).to eq([ 5500, 1000 ])
    expect(inertia_props.fetch("total")).to include("order_count" => 3,
                                                   "amount_including_tax" => 6500)
  end

  it "index excludes sales outside the period" do
    get shipment_report_path, params: { from: (today - 10).iso8601, to: (today - 5).iso8601 }

    expect(inertia_props.fetch("rows")).to be_empty
    expect(inertia_props.fetch("total").fetch("order_count")).to eq(0)
  end

  it "export downloads a CSV" do
    get export_shipment_report_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include("date,carrier,carrier_label,order_count,amount_including_tax")
  end
end
