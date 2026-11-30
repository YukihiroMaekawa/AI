# frozen_string_literal: true

require "test_helper"

# 引当は指定した単一倉庫の中でだけ行う（倉庫を跨がない）
class OrderAllocatorWarehouseTest < ActiveSupport::TestCase
  setup do
    @product = Product.create!(code: "WH-001", name: "倉庫テスト商品", category: "テスト",
                               weight_grams: 100, packing_type: "small")
    # メイン倉庫に3個、サブ倉庫に10個
    @main_stock = create_stocked_product(
      code: @product.code, quantity: 3, shelf: shelves(:a001_001), product: @product
    )[:stock]
    @sub_stock = create_stocked_product(
      code: @product.code, quantity: 10, warehouse: warehouses(:sub), product: @product
    )[:stock]
  end

  def build_order(quantity)
    create_order_with_line(
      order_number: "ORD-WH-#{SecureRandom.hex(3).upcase}", product: @product, quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  test "allocation uses only the specified warehouse and records it on the order" do
    order = build_order(3)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    assert_equal warehouses(:main), order.reload.warehouse
    assert_equal [ @main_stock.id ], order.allocations.map(&:stock_id)
    assert_equal 0, @sub_stock.reload.allocated_quantity
  end

  test "stock in another warehouse does not count toward sufficiency" do
    order = build_order(5) # メイン3個 + サブ10個 = 13個あるが、メインだけでは不足
    assert_raises(OrderAllocator::InsufficientStock) do
      OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    end
    assert_equal "pending", order.reload.status
    assert_equal 0, order.allocations.count
  end

  test "allocation without a warehouse raises" do
    order = build_order(1)
    assert_raises(OrderAllocator::WarehouseRequired) do
      OrderAllocator.new(order).allocate!
    end
  end

  test "plan_for returns no rows when no warehouse is determined" do
    order = build_order(1)
    allocator = OrderAllocator.new(order)

    assert_nil allocator.warehouse
    assert_equal [], allocator.plan_for(order.order_lines.first)
  end

  test "release on a pending order raises" do
    order = build_order(1)
    assert_raises(OrderAllocator::InvalidStatus) do
      OrderAllocator.new(order).release!
    end
    assert_equal "pending", order.reload.status
  end

  test "product stocks are aggregated per warehouse" do
    main_summary = ProductStock.find_by!(product: @product, warehouse: warehouses(:main))
    sub_summary = ProductStock.find_by!(product: @product, warehouse: warehouses(:sub))
    assert_equal 3, main_summary.quantity
    assert_equal 10, sub_summary.quantity
  end

  test "release clears the order warehouse" do
    order = build_order(2)
    OrderAllocator.new(order, warehouse: warehouses(:sub)).allocate!
    OrderAllocator.new(order.reload).release!
    assert_nil order.reload.warehouse
    assert_equal "pending", order.status
  end
end
