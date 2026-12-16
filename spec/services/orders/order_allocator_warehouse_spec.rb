# frozen_string_literal: true

require "rails_helper"

# 引当は指定した単一倉庫の中でだけ行う（倉庫を跨がない）
RSpec.describe Orders::OrderAllocator do
  before do
    @product = create_product(code: "WH-001", name: "倉庫テスト商品", category: "テスト",
                               weight_grams: 100, packing_type: "small")
    # メイン倉庫に3個、サブ倉庫に10個
    @main_stock = create_stocked_product(
      code: @product.sku, quantity: 3, shelf: shelves(:a001_001), product: @product
    )[:stock]
    @sub_stock = create_stocked_product(
      code: @product.sku, quantity: 10, warehouse: warehouses(:sub), product: @product
    )[:stock]
  end

  def build_order(quantity)
    create_order_with_line(
      order_number: "ORD-WH-#{SecureRandom.hex(3).upcase}", product: @product, quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "allocation uses only the specified warehouse and records it on the order" do
    order = build_order(3)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    expect(order.reload.warehouse).to eq(warehouses(:main))
    expect(order.allocations.map(&:stock_id)).to eq([ @main_stock.id ])
    expect(@sub_stock.reload.allocated_quantity).to eq(0)
  end

  it "stock in another warehouse does not count toward sufficiency" do
    order = build_order(5) # メイン3個 + サブ10個 = 13個あるが、メインだけでは不足
    expect {
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    }.to raise_error(Orders::OrderAllocator::InsufficientStock)
    expect(order.reload.status).to eq("pending")
    expect(order.allocations.count).to eq(0)
  end

  it "allocation without a warehouse raises" do
    order = build_order(1)
    expect {
      Orders::OrderAllocator::Allocate.new(order).call
    }.to raise_error(Orders::OrderAllocator::WarehouseRequired)
  end

  it "plan_for returns no rows when no warehouse is determined" do
    order = build_order(1)
    allocator = Orders::OrderAllocator.new(order)

    expect(allocator.warehouse).to be_nil
    expect(allocator.plan_for(order.order_lines.first)).to eq([])
  end

  it "fails with InsufficientStock when the stock was taken by another order after the plan was confirmed" do
    # メイン倉庫の在庫は3個。プラン確認時点では3個の注文に足りている
    order = build_order(3)
    allocator = Orders::OrderAllocator.new(order, warehouse: warehouses(:main))
    expect(allocator.sufficient?).to be(true)

    # その後、別の注文が先に2個引当した（プラン確定後に在庫状況が変わった）
    other = build_order(2)
    Orders::OrderAllocator::Allocate.new(other, warehouse: warehouses(:main)).call

    # 実行時点の在庫で再判定し、不足として失敗する（過剰引当しない）
    expect {
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    }.to raise_error(Orders::OrderAllocator::InsufficientStock)
    expect(order.reload.status).to eq("pending")
    expect(order.allocations.count).to eq(0)
    # 引当済み数は実引当（別注文の2個）と一致したまま
    expect(@main_stock.reload.allocated_quantity).to eq(2)
    expect(@main_stock.allocations.sum(:quantity)).to eq(2)
  end

  it "release on a pending order raises" do
    order = build_order(1)
    expect {
      Orders::OrderAllocator::Release.new(order).call
    }.to raise_error(Orders::OrderAllocator::InvalidStatus)
    expect(order.reload.status).to eq("pending")
  end

  it "product stocks are aggregated per warehouse" do
    main_summary = ProductVariantStock.find_by!(product_variant: @product, warehouse: warehouses(:main))
    sub_summary = ProductVariantStock.find_by!(product_variant: @product, warehouse: warehouses(:sub))
    expect(main_summary.quantity).to eq(3)
    expect(sub_summary.quantity).to eq(10)
  end

  it "release clears the order warehouse" do
    order = build_order(2)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:sub)).call
    Orders::OrderAllocator::Release.new(order.reload).call
    expect(order.reload.warehouse).to be_nil
    expect(order.status).to eq("pending")
  end
end
