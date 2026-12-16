# frozen_string_literal: true

require "rails_helper"

# モデルに寄せた検索・絞り込みクエリのテスト
RSpec.describe "Model queries" do
  it "Product.search filters by partial code, name and category" do
    expect(Product.search(code: "001").to_a).to eq([ products(:one) ])
    expect(Product.search(name: "商品B").to_a).to eq([ products(:two) ])
    expect(Product.search(category: "食品").to_a).to eq([ products(:one) ])
    expect(Product.search.count).to eq(2)
    expect(Product.search(code: "SKU", name: "商品A", category: "食品").to_a).to eq([ products(:one) ])
    expect(Product.search(code: "SKU", name: "商品B", category: "食品").to_a).to be_empty
  end

  it "Product.labeled_options returns id and label ordered by code" do
    expect(Product.labeled_options).to eq(
      [
        { id: products(:one).id, label: "SKU-001 商品A" },
        { id: products(:two).id, label: "SKU-002 商品B" }
      ]
    )
  end

  it "Order.filtered filters by number, product, recipient, status and date range" do
    expect(Order.filtered(order_number: "001").to_a).to eq([ orders(:ord_001) ])
    expect(Order.filtered(product_variant_id: product_variants(:two).id).to_a).to eq([ orders(:ord_002) ])
    expect(Order.filtered(recipient_name: "山田").order(:order_number).pluck(:order_number)).to eq(%w[ORD-2026-001 ORD-2026-003])
    expect(Order.filtered(status: "shipped").to_a).to eq([ orders(:ord_002) ])
    expect(Order.filtered(delivery_from: "2026-12-02").order(:order_number).pluck(:order_number)).to eq(%w[ORD-2026-002 ORD-2026-003])
    expect(Order.filtered(delivery_to: "2026-12-03").order(:order_number).pluck(:order_number)).to eq(%w[ORD-2026-001 ORD-2026-002])
    expect(Order.filtered.count).to eq(3)
    expect(Order.filtered(order_number: "001", status: "shipped").to_a).to be_empty
  end

  it "Order status enum scopes by status" do
    expect(Order.pending.to_a).to eq([ orders(:ord_001) ])
    expect(orders(:ord_001).pending?).to be_truthy
  end

  it "Stock.search filters by product code, name and location" do
    expect(Stock.search(code: "002").to_a).to eq([ stocks(:b_001) ])
    expect(Stock.search(name: "商品A").to_a).to eq([ stocks(:a_001), stocks(:a_002) ])
    expect(Stock.search(location_id: locations(:a002).id).to_a).to eq([ stocks(:b_001) ])
    expect(Stock.search.count).to eq(3)
  end

  it "Stock.search filters by warehouse" do
    sub_stock = create_stocked_product(code: "WQ-001", quantity: 7, warehouse: warehouses(:sub))[:stock]

    expect(Stock.search(warehouse_id: warehouses(:main).id).to_a).to eq([ stocks(:a_001), stocks(:a_002), stocks(:b_001) ])
    expect(Stock.search(warehouse_id: warehouses(:sub).id).to_a).to eq([ sub_stock ])
  end

  it "Stock.in_warehouse filters stocks by warehouse" do
    sub_stock = create_stocked_product(code: "WQ-002", quantity: 7, warehouse: warehouses(:sub))[:stock]

    expect(Stock.in_warehouse(warehouses(:main).id).to_a.sort_by(&:id)).to eq([ stocks(:a_001), stocks(:a_002), stocks(:b_001) ].sort_by(&:id))
    expect(Stock.in_warehouse(warehouses(:sub).id).to_a).to eq([ sub_stock ])
  end

  it "Shelf.ordered and in_location" do
    expect(Shelf.ordered.in_location(locations(:a001).id).to_a).to eq([ shelves(:a001_001), shelves(:a001_002) ])
    expect(Shelf.ordered.in_location(nil).count).to eq(3)
    expect(Shelf.ordered.in_location("").count).to eq(3)
  end

  it "Shelf.labeled_options uses full label" do
    options = Shelf.labeled_options
    expect(options.first[:label]).to eq("A001 第1倉庫 / 棚001")
  end

  it "Location.with_shelves_count counts shelves per location" do
    counts = Location.ordered.with_shelves_count.map { |loc| [ loc.code, loc.shelves_count ] }
    expect(counts).to eq([ [ "A001", 2 ], [ "A002", 1 ] ])
  end

  it "Location.labeled_options returns id and label ordered by code" do
    expect(Location.labeled_options).to eq(
      [
        { id: locations(:a001).id, label: "A001 第1倉庫" },
        { id: locations(:a002).id, label: "A002 第2倉庫" }
      ]
    )
  end
end
