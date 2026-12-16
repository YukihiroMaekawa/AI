# frozen_string_literal: true

require "rails_helper"

# 引当の按分順は FEFO（賞味期限の早い順 → 同期限ならロケ棚順 → 期限なしは最後尾）。
# 期限切れ数は引当可能数から差し引かれる
RSpec.describe "Orders::OrderAllocator FEFO" do
  def plan_takes(order, product)
    Orders::OrderAllocator.new(order, warehouse: warehouses(:main))
                  .plan_for(order.order_lines.find_by!(product_variant: product))
                  .select { |row| row[:take] > 0 }
                  .map { |row| [ row[:stock], row[:take] ] }
  end

  it "allocates from the earliest expiry lot first, regardless of shelf order" do
    product, stocks = create_product_with_lots([
      { quantity: 5, expiry_date: Date.new(2027, 6, 30) },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-001", product: product, quantity: 7)

    takes = plan_takes(order, product)

    expect(takes).to eq([ [ stocks[1], 5 ], [ stocks[0], 2 ] ])
  end

  it "falls back to shelf order within the same expiry date" do
    product, stocks = create_product_with_lots([
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-002", product: product, quantity: 7)

    expect(plan_takes(order, product)).to eq([ [ stocks[0], 5 ], [ stocks[1], 2 ] ])
  end

  it "uses no-expiry lots last" do
    product, stocks = create_product_with_lots([
      { quantity: 5, expiry_date: nil },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-003", product: product, quantity: 7)

    expect(plan_takes(order, product)).to eq([ [ stocks[1], 5 ], [ stocks[0], 2 ] ])
  end

  it "excludes the expired quantity from allocation" do
    product, stocks = create_product_with_lots([
      { quantity: 10, expiry_date: Date.new(2026, 12, 1), expired_quantity: 10 },
      { quantity: 5, expiry_date: nil }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-004", product: product, quantity: 5)

    expect(plan_takes(order, product)).to eq([ [ stocks[1], 5 ] ])

    big_order = create_order_with_line(order_number: "ORD-FEFO-005", product: product, quantity: 6)
    expect {
      Orders::OrderAllocator::Allocate.new(big_order, warehouse: warehouses(:main)).call
    }.to raise_error(Orders::OrderAllocator::InsufficientStock)
  end

  it "creates allocations per lot in FEFO order" do
    product, stocks = create_product_with_lots([
      { quantity: 5, expiry_date: Date.new(2027, 6, 30) },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-006", product: product, quantity: 7)

    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call

    allocations = order.allocations.order(:id)
    expect(allocations.map { |a| [ a.stock, a.quantity ] })
      .to eq([ [ stocks[1], 5 ], [ stocks[0], 2 ] ])
    expect(stocks[1].reload.allocated_quantity).to eq(5)
    expect(stocks[0].reload.allocated_quantity).to eq(2)
  end
end
