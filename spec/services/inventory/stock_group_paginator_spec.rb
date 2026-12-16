# frozen_string_literal: true

require "rails_helper"

# 在庫一覧のグループ単位ページング（Inventory::StockGroupPaginator）の単体テスト。
# グループ化・集計のマージ・並び順・ページ切り出しの規則を担保する。
RSpec.describe Inventory::StockGroupPaginator do
  before do
    @main = warehouses(:main)
    @shelf1 = shelves(:a001_001)
    @shelf2 = shelves(:a001_002)
  end

  # テストで作った商品だけに絞ったスコープ（フィクスチャの在庫を混ぜない）
  def scope_for(*products)
    Stock.search.where(product_variant_id: products.map(&:id))
  end

  def stock_product(code:, shelf:, quantity:, allocated_quantity: 0, product: nil)
    create_stocked_product(code: code, quantity: quantity,
                           allocated_quantity: allocated_quantity,
                           shelf: shelf, product: product)[:product]
  end

  it "stocks of the same SKU and warehouse merge into one group with product stock totals" do
    product = stock_product(code: "PG-001", shelf: @shelf1, quantity: 10, allocated_quantity: 4)
    stock_product(code: "PG-001", shelf: @shelf2, quantity: 5, product: product)

    paginator = Inventory::StockGroupPaginator.new(scope_for(product), page: 1)

    expect(paginator.groups.size).to eq(1)
    group = paginator.groups.first
    expect(group[:warehouse][:id]).to eq(@main.id)
    expect(group[:product_variant][:id]).to eq(product.id)
    expect(group[:total_quantity]).to eq(15)
    expect(group[:total_allocated]).to eq(4)
    expect(group[:total_available]).to eq(11)
    expect(group[:stocks].size).to eq(2)
    expect(paginator.pagination).to eq({ page: 1, total_pages: 1, total_count: 1 })
  end

  it "groups are ordered by warehouse code then SKU" do
    product_b = stock_product(code: "PG-B", shelf: @shelf1, quantity: 1)
    product_a = stock_product(code: "PG-A", shelf: @shelf1, quantity: 1)
    sub_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
    sub_shelf = Shelf.create!(location: sub_location, code: "001", name: "棚")
    product_sub = stock_product(code: "PG-S", shelf: sub_shelf, quantity: 1)

    paginator = Inventory::StockGroupPaginator.new(scope_for(product_a, product_b, product_sub), page: 1)

    order = paginator.groups.map { |g| [ g[:warehouse][:code], g[:product_variant][:sku] ] }
    expect(order).to eq([ [ "MAIN", "PG-A" ], [ "MAIN", "PG-B" ], [ "SUB", "PG-S" ] ])
  end

  it "paginates by group and never splits a group across pages" do
    multi = stock_product(code: "PG-001", shelf: @shelf1, quantity: 3)
    stock_product(code: "PG-001", shelf: @shelf2, quantity: 2, product: multi)
    other1 = stock_product(code: "PG-002", shelf: @shelf1, quantity: 1)
    other2 = stock_product(code: "PG-003", shelf: @shelf1, quantity: 1)
    scope = scope_for(multi, other1, other2)

    page1 = Inventory::StockGroupPaginator.new(scope, page: 1, per_page: 2)
    expect(page1.groups.size).to eq(2)
    expect(page1.groups.first[:stocks].size).to eq(2)
    expect(page1.pagination).to eq({ page: 1, total_pages: 2, total_count: 3 })

    page2 = Inventory::StockGroupPaginator.new(scope, page: 2, per_page: 2)
    expect(page2.groups.size).to eq(1)
    expect(page2.groups.first[:product_variant][:id]).to eq(other2.id)
  end

  it "page below 1 is clamped to the first page" do
    product = stock_product(code: "PG-001", shelf: @shelf1, quantity: 1)
    paginator = Inventory::StockGroupPaginator.new(scope_for(product), page: 0)
    expect(paginator.pagination[:page]).to eq(1)
    expect(paginator.groups.size).to eq(1)
  end

  it "a group without a SKU stock summary falls back to zero totals" do
    product = stock_product(code: "PG-NS", shelf: @shelf1, quantity: 9, allocated_quantity: 2)
    ProductVariantStock.where(product_variant: product, warehouse: @main).delete_all

    paginator = Inventory::StockGroupPaginator.new(scope_for(product), page: 1)

    expect(paginator.groups.size).to eq(1)
    group = paginator.groups.first
    expect(group[:total_quantity]).to eq(0)
    expect(group[:total_allocated]).to eq(0)
    expect(group[:total_available]).to eq(0)
    expect(group[:stocks].size).to eq(1)
  end

  it "empty scope returns no groups and a single empty page" do
    paginator = Inventory::StockGroupPaginator.new(Stock.search.where(product_variant_id: []), page: 1)
    expect(paginator.groups).to eq([])
    expect(paginator.pagination).to eq({ page: 1, total_pages: 1, total_count: 0 })
  end
end
