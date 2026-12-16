# frozen_string_literal: true

require "rails_helper"

# 引当の複合条件（C2相当）: 引当済み数と期限切れ数の同時差引、引当可能数の
# 0丸め（ロット単位）、複数明細の充足・不足の組み合わせを固定する。
# 単独条件の検証は order_allocator_fefo_spec / order_allocator_warehouse_spec が担う。
RSpec.describe "Orders::OrderAllocator combinations" do
  it "subtracts both allocated and expired quantities from a lot before taking" do
    product, stocks = create_product_with_lots([
      # 引当可能数 = 10 - 3（引当済） - 4（期限切れ） = 3
      { quantity: 10, expiry_date: Date.new(2027, 3, 31), allocated_quantity: 3, expired_quantity: 4 },
      { quantity: 5, expiry_date: Date.new(2027, 6, 30) }
    ])
    order = create_order_with_lines(lines: [ [ product, 6 ] ])

    allocator = Orders::OrderAllocator.new(order, warehouse: warehouses(:main))
    takes = allocator.plan_for(order.order_lines.first)
                     .select { |row| row[:take] > 0 }
                     .map { |row| [ row[:stock], row[:take] ] }
    expect(takes).to eq([ [ stocks[0], 3 ], [ stocks[1], 3 ] ])

    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    expect(stocks[0].reload.allocated_quantity).to eq(6) # 既存3 + 今回3
    expect(stocks[1].reload.allocated_quantity).to eq(3)
  end

  it "floors a lot's allocatable quantity at zero instead of offsetting other lots" do
    product, stocks = create_product_with_lots([
      # 引当可能数 = 5 - 4 - 3 = -2 → 0 に丸める（他のロットを食わない）
      { quantity: 5, expiry_date: Date.new(2027, 3, 31), allocated_quantity: 4, expired_quantity: 3 },
      { quantity: 5, expiry_date: nil }
    ])
    order = create_order_with_lines(lines: [ [ product, 5 ] ])

    allocator = Orders::OrderAllocator.new(order, warehouse: warehouses(:main))
    plan = allocator.plans.first
    expect(plan[:total_available]).to eq(5)
    expect(plan[:sufficient]).to be(true)

    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    expect(order.allocations.map { |a| [ a.stock, a.quantity ] }).to eq([ [ stocks[1], 5 ] ])
    expect(stocks[0].reload.allocated_quantity).to eq(4)
  end

  it "allocates nothing when a later line is insufficient, and reports that line" do
    p1 = create_stocked_product(code: "ALC-P1", quantity: 10, shelf: shelves(:a001_001))[:product]
    p2 = create_stocked_product(code: "ALC-P2", quantity: 2, shelf: shelves(:a001_001))[:product]
    order = create_order_with_lines(lines: [ [ p1, 5 ], [ p2, 4 ] ])

    error = nil
    begin
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    rescue Orders::OrderAllocator::InsufficientStock => e
      error = e
    end

    expect(error).to be_present
    expect(error.required).to eq(4)
    expect(error.available).to eq(2)
    # 充足していた1明細目も含め、部分引当は一切作られない
    expect(order.reload.status).to eq("pending")
    expect(order.allocations.count).to eq(0)
    expect(Stock.find_by!(product_variant: p1, shelf: shelves(:a001_001)).allocated_quantity).to eq(0)
  end

  it "reports the first insufficient line when several lines are short" do
    p1 = create_stocked_product(code: "ALC-P3", quantity: 10, shelf: shelves(:a001_001))[:product]
    p2 = create_stocked_product(code: "ALC-P4", quantity: 2, shelf: shelves(:a001_001))[:product]
    order = create_order_with_lines(lines: [ [ p1, 20 ], [ p2, 4 ] ])

    error = nil
    begin
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    rescue Orders::OrderAllocator::InsufficientStock => e
      error = e
    end

    expect(error).to be_present
    expect(error.required).to eq(20)
    expect(error.available).to eq(10)
  end
end
