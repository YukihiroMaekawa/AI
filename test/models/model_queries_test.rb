# frozen_string_literal: true

require "test_helper"

# モデルに寄せた検索・絞り込みクエリのテスト
class ModelQueriesTest < ActiveSupport::TestCase
  test "Product.search filters by partial code, name and category" do
    assert_equal [ products(:one) ], Product.search(code: "001").to_a
    assert_equal [ products(:two) ], Product.search(name: "商品B").to_a
    assert_equal [ products(:one) ], Product.search(category: "食品").to_a
    assert_equal 2, Product.search.count
    assert_equal [ products(:one) ], Product.search(code: "SKU", name: "商品A", category: "食品").to_a
    assert_empty Product.search(code: "SKU", name: "商品B", category: "食品").to_a
  end

  test "Product.labeled_options returns id and label ordered by code" do
    assert_equal(
      [
        { id: products(:one).id, label: "SKU-001 商品A" },
        { id: products(:two).id, label: "SKU-002 商品B" }
      ],
      Product.labeled_options
    )
  end

  test "Order.filtered filters by number, product, recipient, status and date range" do
    assert_equal [ orders(:ord_001) ], Order.filtered(order_number: "001").to_a
    assert_equal [ orders(:ord_002) ], Order.filtered(product_id: products(:two).id).to_a
    assert_equal %w[ORD-2026-001 ORD-2026-003], Order.filtered(recipient_name: "山田").order(:order_number).pluck(:order_number)
    assert_equal [ orders(:ord_002) ], Order.filtered(status: "shipped").to_a
    assert_equal %w[ORD-2026-002 ORD-2026-003],
                 Order.filtered(delivery_from: "2026-12-02").order(:order_number).pluck(:order_number)
    assert_equal %w[ORD-2026-001 ORD-2026-002],
                 Order.filtered(delivery_to: "2026-12-03").order(:order_number).pluck(:order_number)
    assert_equal 3, Order.filtered.count
    assert_empty Order.filtered(order_number: "001", status: "shipped").to_a
  end

  test "Order status enum scopes by status" do
    assert_equal [ orders(:ord_001) ], Order.pending.to_a
    assert orders(:ord_001).pending?
  end

  test "Stock.search filters by product code, name and location" do
    assert_equal [ stocks(:b_001) ], Stock.search(code: "002").to_a
    assert_equal [ stocks(:a_001), stocks(:a_002) ], Stock.search(name: "商品A").to_a
    assert_equal [ stocks(:b_001) ], Stock.search(location_id: locations(:a002).id).to_a
    assert_equal 3, Stock.search.count
  end

  test "Stock.search filters by warehouse" do
    sub_stock = create_stocked_product(code: "WQ-001", quantity: 7, warehouse: warehouses(:sub))[:stock]

    assert_equal [ stocks(:a_001), stocks(:a_002), stocks(:b_001) ],
                 Stock.search(warehouse_id: warehouses(:main).id).to_a
    assert_equal [ sub_stock ], Stock.search(warehouse_id: warehouses(:sub).id).to_a
  end

  test "Stock.in_warehouse filters stocks by warehouse" do
    sub_stock = create_stocked_product(code: "WQ-002", quantity: 7, warehouse: warehouses(:sub))[:stock]

    assert_equal [ stocks(:a_001), stocks(:a_002), stocks(:b_001) ].sort_by(&:id),
                 Stock.in_warehouse(warehouses(:main).id).to_a.sort_by(&:id)
    assert_equal [ sub_stock ], Stock.in_warehouse(warehouses(:sub).id).to_a
  end

  test "Shelf.ordered and in_location" do
    assert_equal [ shelves(:a001_001), shelves(:a001_002) ], Shelf.ordered.in_location(locations(:a001).id).to_a
    assert_equal 3, Shelf.ordered.in_location(nil).count
    assert_equal 3, Shelf.ordered.in_location("").count
  end

  test "Shelf.labeled_options uses full label" do
    options = Shelf.labeled_options
    assert_equal "A001 第1倉庫 / 棚001", options.first[:label]
  end

  test "Location.with_shelves_count counts shelves per location" do
    counts = Location.ordered.with_shelves_count.map { |loc| [ loc.code, loc.shelves_count ] }
    assert_equal [ [ "A001", 2 ], [ "A002", 1 ] ], counts
  end

  test "Location.labeled_options returns id and label ordered by code" do
    assert_equal(
      [
        { id: locations(:a001).id, label: "A001 第1倉庫" },
        { id: locations(:a002).id, label: "A002 第2倉庫" }
      ],
      Location.labeled_options
    )
  end
end
