# frozen_string_literal: true

require "test_helper"

# 在庫一覧のグループ単位ページング（StockGroupPaginator）の単体テスト。
# グループ化・集計のマージ・並び順・ページ切り出しの規則を担保する。
class StockGroupPaginatorTest < ActiveSupport::TestCase
  setup do
    @main = warehouses(:main)
    @shelf1 = shelves(:a001_001)
    @shelf2 = shelves(:a001_002)
  end

  # テストで作った商品だけに絞ったスコープ（フィクスチャの在庫を混ぜない）
  def scope_for(*products)
    Stock.search.where(product_id: products.map(&:id))
  end

  def stock_product(code:, shelf:, quantity:, allocated_quantity: 0, product: nil)
    create_stocked_product(code: code, quantity: quantity,
                           allocated_quantity: allocated_quantity,
                           shelf: shelf, product: product)[:product]
  end

  test "stocks of the same product and warehouse merge into one group with product stock totals" do
    product = stock_product(code: "PG-001", shelf: @shelf1, quantity: 10, allocated_quantity: 4)
    stock_product(code: "PG-001", shelf: @shelf2, quantity: 5, product: product)

    paginator = StockGroupPaginator.new(scope_for(product), page: 1)

    assert_equal 1, paginator.groups.size
    group = paginator.groups.first
    assert_equal @main.id, group[:warehouse][:id]
    assert_equal product.id, group[:product][:id]
    assert_equal 15, group[:total_quantity]
    assert_equal 4, group[:total_allocated]
    assert_equal 11, group[:total_available]
    assert_equal 2, group[:stocks].size
    assert_equal({ page: 1, total_pages: 1, total_count: 1 }, paginator.pagination)
  end

  test "groups are ordered by warehouse code then product code" do
    product_b = stock_product(code: "PG-B", shelf: @shelf1, quantity: 1)
    product_a = stock_product(code: "PG-A", shelf: @shelf1, quantity: 1)
    sub_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
    sub_shelf = Shelf.create!(location: sub_location, code: "001", name: "棚")
    product_sub = stock_product(code: "PG-S", shelf: sub_shelf, quantity: 1)

    paginator = StockGroupPaginator.new(scope_for(product_a, product_b, product_sub), page: 1)

    order = paginator.groups.map { |g| [ g[:warehouse][:code], g[:product][:code] ] }
    assert_equal [ [ "MAIN", "PG-A" ], [ "MAIN", "PG-B" ], [ "SUB", "PG-S" ] ], order
  end

  test "paginates by group and never splits a group across pages" do
    multi = stock_product(code: "PG-001", shelf: @shelf1, quantity: 3)
    stock_product(code: "PG-001", shelf: @shelf2, quantity: 2, product: multi)
    other1 = stock_product(code: "PG-002", shelf: @shelf1, quantity: 1)
    other2 = stock_product(code: "PG-003", shelf: @shelf1, quantity: 1)
    scope = scope_for(multi, other1, other2)

    page1 = StockGroupPaginator.new(scope, page: 1, per_page: 2)
    assert_equal 2, page1.groups.size
    assert_equal 2, page1.groups.first[:stocks].size
    assert_equal({ page: 1, total_pages: 2, total_count: 3 }, page1.pagination)

    page2 = StockGroupPaginator.new(scope, page: 2, per_page: 2)
    assert_equal 1, page2.groups.size
    assert_equal other2.id, page2.groups.first[:product][:id]
  end

  test "page below 1 is clamped to the first page" do
    product = stock_product(code: "PG-001", shelf: @shelf1, quantity: 1)
    paginator = StockGroupPaginator.new(scope_for(product), page: 0)
    assert_equal 1, paginator.pagination[:page]
    assert_equal 1, paginator.groups.size
  end

  test "a group without a product stock summary falls back to zero totals" do
    product = stock_product(code: "PG-NS", shelf: @shelf1, quantity: 9, allocated_quantity: 2)
    ProductStock.where(product: product, warehouse: @main).delete_all

    paginator = StockGroupPaginator.new(scope_for(product), page: 1)

    assert_equal 1, paginator.groups.size
    group = paginator.groups.first
    assert_equal 0, group[:total_quantity]
    assert_equal 0, group[:total_allocated]
    assert_equal 0, group[:total_available]
    assert_equal 1, group[:stocks].size
  end

  test "empty scope returns no groups and a single empty page" do
    paginator = StockGroupPaginator.new(Stock.search.where(product_id: []), page: 1)
    assert_equal [], paginator.groups
    assert_equal({ page: 1, total_pages: 1, total_count: 0 }, paginator.pagination)
  end
end
