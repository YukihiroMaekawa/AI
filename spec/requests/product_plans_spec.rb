# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ProductPlans" do
  it "index lists plans with sales period" do
    ProductPlan.create!(code: "2026SS", name: "2026春物",
                        sales_start_on: Date.current, sales_end_on: Date.current + 30)
    get product_plans_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("2026春物")
  end

  it "create with sales period" do
    expect {
      post product_plans_path, params: { product_plan: {
        code: "2026SS", name: "2026春物",
        sales_start_on: Date.current.iso8601, sales_end_on: (Date.current + 30).iso8601
      } }
    }.to change { ProductPlan.count }.by(1)
    expect(response).to redirect_to(product_plans_path)
  end

  it "creates a ticket sales plan with an artist and issuance method" do
    post product_plans_path, params: { product_plan: {
      name: "2026年 夏ツアー", sales_type: "ticket",
      artist_id: artists(:tour_artist).id, sales_unit_id: sales_units(:summer_festival_fc).id,
      ticket_issuance_method: "qr"
    } }

    plan = ProductPlan.find_by!(code: "TOUR-2026-SUMMER-FC")
    expect(response).to redirect_to(product_plans_path)
    expect(plan).to have_attributes(sales_type: "ticket", ticket_issuance_method: "qr")
    expect(plan.artist).to eq(artists(:tour_artist))
    expect(plan.sales_unit).to eq(sales_units(:summer_festival_fc))
  end

  it "creates a separate plan code for each sales unit in the same tour" do
    [ sales_units(:summer_festival_fc), sales_units(:summer_festival_first) ].each do |unit|
      post product_plans_path, params: { product_plan: {
        name: unit.name, sales_type: "ticket",
        artist_id: artists(:tour_artist).id, sales_unit_id: unit.id,
        ticket_issuance_method: "qr"
      } }
    end

    expect(ProductPlan.where(sales_unit: sales_units(:summer_festival_fc)).pluck(:code))
      .to eq([ "TOUR-2026-SUMMER-FC" ])
    expect(ProductPlan.where(sales_unit: sales_units(:summer_festival_first)).pluck(:code))
      .to eq([ "TOUR-2026-SUMMER-1ST" ])
  end

  it "product can be registered with plan and variant attributes" do
    plan = ProductPlan.create!(code: "2026SS", name: "2026春物")
    post products_path, params: { product: {
      code: "0001", name: "テスト", product_plan_id: plan.id,
      product_variants_attributes: [ {
        sales_code: "SALE-0001", sku: "SKU-0001", color: "赤", size: "M",
        product_registry_attributes: { category: "衣料", weight_grams: 100,
                                       packing_type: "small" }
      } ]
    } }
    product = Product.find_by!(code: "0001")
    variant = product.product_variants.first
    expect(product.product_plan).to eq(plan)
    expect(variant.sales_code).to eq("SALE-0001")
    expect(variant.color).to eq("赤")
    expect(variant.size).to eq("M")
  end
end
