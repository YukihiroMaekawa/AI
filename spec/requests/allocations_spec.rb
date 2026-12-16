# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Allocations" do
  # fixtures: 商品A(one) は A001/棚001 に10個、A001/棚002 に20個（合計30）
  def make_order(quantity, number: "ORD-ALLOC-001")
    create_order_with_line(
      order_number: number, product: products(:one), quantity: quantity,
      recipient_name: "引当太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "multi-line order allocates every line and fails atomically when one line is short" do
    order = create_order_with_line(
      order_number: "ORD-ALLOC-MULTI", product: products(:one), quantity: 5,
      recipient_name: "複数明細", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    order.order_lines.create!(product_variant: product_variants(:two), quantity: 3)

    post order_allocation_path(order)
    expect(response).to redirect_to(orders_path)
    expect(order.reload.status).to eq("allocated")
    expect(order.allocations.count).to eq(2)
    expect(order.allocations.where(order_line: order.order_lines.first).sum(:quantity)).to eq(5)
    expect(order.allocations.where(order_line: order.order_lines.second).sum(:quantity)).to eq(3)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(5)

    short = create_order_with_line(
      order_number: "ORD-ALLOC-SHORT", product: products(:one), quantity: 1,
      recipient_name: "不足混在", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    short.order_lines.create!(product_variant: product_variants(:two), quantity: 999)
    expect {
      post order_allocation_path(short)
    }.not_to change { Allocation.count }
    expect(short.reload.status).to eq("pending")
  end

  it "allocation page renders the orders/allocation component" do
    get order_allocation_path(orders(:ord_001))
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"orders/allocation"')
    expect(response.body).to include('"order_number":"ORD-2026-001"')
  end

  context "allocating an order that spans two shelves" do
    before do
      @order = make_order(25)
      post order_allocation_path(@order)
      @order.reload
    end

    it "redirects to the order list and marks the order allocated" do
      expect(response).to redirect_to(orders_path)
      expect(@order.status).to eq("allocated")
    end

    it "splits from the youngest shelf first" do
      expect(@order.allocations.count).to eq(2)
      by_shelf = @order.allocations.joins(:stock).index_by { |a| a.stock.shelf.code }
      expect(by_shelf["001"].quantity).to eq(10)
      expect(by_shelf["002"].quantity).to eq(15)
    end

    it "keeps stock quantities and only reduces available quantity" do
      # 在庫数は減らず、引当可能数だけが減る
      stock1 = stocks(:a_001)
      expect(stock1.quantity).to eq(10)
      expect(stock1.allocated_quantity).to eq(10)
      expect(stock1.available_quantity).to eq(0)
      expect(stocks(:a_002).available_quantity).to eq(5)
    end
  end

  it "second allocation uses remaining available quantity" do
    Orders::OrderAllocator::Allocate.new(make_order(25), warehouse: warehouses(:main)).call
    order2 = make_order(5, number: "ORD-ALLOC-002")
    Orders::OrderAllocator::Allocate.new(order2, warehouse: warehouses(:main)).call
    expect(order2.allocations.count).to eq(1)
    expect(order2.allocations.first.quantity).to eq(5)
    expect(order2.allocations.first.stock.shelf).to eq(shelves(:a001_002))
  end

  it "insufficient stock raises and creates no allocations" do
    order = make_order(31)
    expect {
      expect {
        Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      }.to raise_error(Orders::OrderAllocator::InsufficientStock)
    }.not_to change { Allocation.count }
    expect(order.reload.status).to eq("pending")

    post order_allocation_path(order)
    expect(response).to redirect_to(order_allocation_path(order))
  end

  it "release restores the order to pending and frees the stock" do
    order = make_order(10)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    delete order_allocation_path(order)
    expect(response).to redirect_to(orders_path)
    expect(order.reload.status).to eq("pending")
    expect(order.allocations.count).to eq(0)
    expect(stocks(:a_001).available_quantity).to eq(10)
  end

  it "allocated order cannot be edited until released" do
    order = make_order(3)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    patch order_path(order), params: { order: {
      lines: [ { product_variant_id: product_variants(:one).id, quantity: 5 } ], recipient_name: "変更",
      recipient_address: "変更", recipient_phone: "", delivery_date: "2026-12-21", status: "allocated"
    } }
    expect(order.reload.total_quantity).to eq(3)
  end

  it "allocation page shows preview plan and allocated rows" do
    order = make_order(12)
    get order_allocation_path(order)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"mode":"preview"')
    expect(response.body).to include('"take":10')
    expect(response.body).to include('"take":2')

    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    get order_allocation_path(order)
    expect(response.body).to include('"mode":"allocated"')
  end

  it "allocating a non-pending order is rejected" do
    order = orders(:ord_002) # shipped
    expect {
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    }.to raise_error(Orders::OrderAllocator::InvalidStatus)
  end
end
