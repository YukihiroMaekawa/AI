# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Tour and sales unit models" do
  it "allows the same sales-unit code in different tours and composes plan codes" do
    tour = Tour.create!(code: "TOUR-OTHER", name: "別ツアー")
    other_fc = SalesUnit.create!(tour: tour, code: "FC", name: "ファンクラブ")

    expect(other_fc.product_plan_code).to eq("TOUR-OTHER-FC")
    expect(sales_units(:summer_festival_fc).product_plan_code).to eq("TOUR-2026-SUMMER-FC")
  end

  it "keeps codes and parent tours stable while sales units and plans are referenced" do
    tour = tours(:summer_festival)
    sales_unit = sales_units(:summer_festival_fc)

    tour.code = "TOUR-CHANGED"
    expect(tour).not_to be_valid
    tour.reload

    plan = ProductPlan.create!(
      name: "夏フェス FC",
      artist: artists(:tour_artist),
      sales_unit: sales_unit,
      sales_type: "ticket",
      ticket_issuance_method: "qr"
    )

    sales_unit.tour = Tour.create!(code: "TOUR-OTHER", name: "別ツアー")
    expect(sales_unit).not_to be_valid
    sales_unit.reload

    sales_unit.code = "CHANGED"
    expect(sales_unit).not_to be_valid
    sales_unit.reload

    product = plan.products.build(code: "SUMMER-FC-TOKYO", name: "東京公演",
                                  venue: venues(:tokyo_dome))
    variant = product.product_variants.build(sales_code: "SUMMER-FC-TOKYO-S",
                                             sku: "SUMMER-FC-TOKYO-SKU", ticket_type: "S席")
    variant.build_product_registry(artist_ticket: true)
    product.save!
    plan.sales_unit = sales_units(:summer_festival_first)
    expect(plan).not_to be_valid
    expect(plan.errors[:sales_unit]).to be_present
  end
end
