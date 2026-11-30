# frozen_string_literal: true

require "test_helper"

class AllocationsIntegrationTest < ActionDispatch::IntegrationTest
  # fixtures: 商品A(one) は A001/棚001 に10個、A001/棚002 に20個（合計30）
  def make_order(quantity, number: "ORD-ALLOC-001")
    create_order_with_line(
      order_number: number, product: products(:one), quantity: quantity,
      recipient_name: "引当太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  test "multi-line order allocates every line and fails atomically when one line is short" do
    order = create_order_with_line(
      order_number: "ORD-ALLOC-MULTI", product: products(:one), quantity: 5,
      recipient_name: "複数明細", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    order.order_lines.create!(product: products(:two), quantity: 3)

    post order_allocation_path(order)
    assert_redirected_to orders_path
    assert_equal "allocated", order.reload.status
    assert_equal 2, order.allocations.count
    assert_equal 5, order.allocations.where(order_line: order.order_lines.first).sum(:quantity)
    assert_equal 3, order.allocations.where(order_line: order.order_lines.second).sum(:quantity)
    assert_equal 5, stocks(:a_001).reload.allocated_quantity

    short = create_order_with_line(
      order_number: "ORD-ALLOC-SHORT", product: products(:one), quantity: 1,
      recipient_name: "不足混在", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    short.order_lines.create!(product: products(:two), quantity: 999)
    assert_no_difference "Allocation.count" do
      post order_allocation_path(short)
    end
    assert_equal "pending", short.reload.status
  end

  test "allocation page renders the orders/allocation component" do
    get order_allocation_path(orders(:ord_001))
    assert_response :success
    assert_match '"component":"orders/allocation"', response.body
    assert_match '"order_number":"ORD-2026-001"', response.body
  end

  test "allocation splits from the youngest shelf first and keeps stock quantities" do
    order = make_order(25)
    post order_allocation_path(order)
    assert_redirected_to orders_path

    order.reload
    assert_equal "allocated", order.status
    assert_equal 2, order.allocations.count
    by_shelf = order.allocations.joins(:stock).index_by { |a| a.stock.shelf.code }
    assert_equal 10, by_shelf["001"].quantity
    assert_equal 15, by_shelf["002"].quantity

    # 在庫数は減らず、引当可能数だけが減る
    stock1 = stocks(:a_001)
    assert_equal 10, stock1.quantity
    assert_equal 10, stock1.allocated_quantity
    assert_equal 0, stock1.available_quantity
    stock2 = stocks(:a_002)
    assert_equal 5, stock2.available_quantity
  end

  test "second allocation uses remaining available quantity" do
    OrderAllocator.new(make_order(25), warehouse: warehouses(:main)).allocate!
    order2 = make_order(5, number: "ORD-ALLOC-002")
    OrderAllocator.new(order2, warehouse: warehouses(:main)).allocate!
    assert_equal 1, order2.allocations.count
    assert_equal 5, order2.allocations.first.quantity
    assert_equal shelves(:a001_002), order2.allocations.first.stock.shelf
  end

  test "insufficient stock raises and creates no allocations" do
    order = make_order(31)
    assert_no_difference "Allocation.count" do
      assert_raises(OrderAllocator::InsufficientStock) do
        OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
      end
    end
    assert_equal "pending", order.reload.status

    post order_allocation_path(order)
    assert_redirected_to order_allocation_path(order)
  end

  test "release restores the order to pending and frees the stock" do
    order = make_order(10)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    delete order_allocation_path(order)
    assert_redirected_to orders_path
    assert_equal "pending", order.reload.status
    assert_equal 0, order.allocations.count
    assert_equal 10, stocks(:a_001).available_quantity
  end

  test "allocated order cannot be edited until released" do
    order = make_order(3)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    patch order_path(order), params: { order: {
      lines: [ { product_id: products(:one).id, quantity: 5 } ], recipient_name: "変更",
      recipient_address: "変更", recipient_phone: "", delivery_date: "2026-12-21", status: "allocated"
    } }
    assert_equal 3, order.reload.total_quantity
  end

  test "allocation page shows preview plan and allocated rows" do
    order = make_order(12)
    get order_allocation_path(order)
    assert_response :success
    assert_match '"mode":"preview"', response.body
    assert_match '"take":10', response.body
    assert_match '"take":2', response.body

    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    get order_allocation_path(order)
    assert_match '"mode":"allocated"', response.body
  end

  test "allocating a non-pending order is rejected" do
    order = orders(:ord_002) # shipped
    assert_raises(OrderAllocator::InvalidStatus) do
      OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    end
  end
end
