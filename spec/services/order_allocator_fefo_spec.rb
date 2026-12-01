# frozen_string_literal: true

require "rails_helper"

# 引当の按分順は FEFO（賞味期限の早い順 → 同期限ならロケ棚順 → 期限なしは最後尾）。
# 期限切れ数は引当可能数から差し引かれる
RSpec.describe "OrderAllocator FEFO" do
  def build_product_with_lots(lots)
    warehouse = warehouses(:main)
    location = Location.create!(warehouse: warehouse, code: "FEFO-#{SecureRandom.hex(2).upcase}",
                                name: "FEFOロケ")
    product = Product.create!(code: "SKU-FEFO-#{SecureRandom.hex(2).upcase}", name: "FEFO商品",
                              category: "テスト", weight_grams: 100, packing_type: "small")
    stocks = lots.each_with_index.map do |lot, index|
      shelf = Shelf.create!(location: location, code: format("%03d", index + 1), name: "棚#{index + 1}")
      stock = Stock.create!(product: product, shelf: shelf, quantity: lot[:quantity],
                            expiry_date: lot[:expiry_date])
      stock.update!(expired_quantity: lot[:expired_quantity]) if lot[:expired_quantity]
      stock
    end
    [ product, stocks ]
  end

  def plan_takes(order, product)
    OrderAllocator.new(order, warehouse: warehouses(:main))
                  .plan_for(order.order_lines.find_by!(product: product))
                  .select { |row| row[:take] > 0 }
                  .map { |row| [ row[:stock], row[:take] ] }
  end

  it "allocates from the earliest expiry lot first, regardless of shelf order" do
    product, stocks = build_product_with_lots([
      { quantity: 5, expiry_date: Date.new(2027, 6, 30) },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-001", product: product, quantity: 7)

    takes = plan_takes(order, product)

    expect(takes).to eq([ [ stocks[1], 5 ], [ stocks[0], 2 ] ])
  end

  it "falls back to shelf order within the same expiry date" do
    product, stocks = build_product_with_lots([
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-002", product: product, quantity: 7)

    expect(plan_takes(order, product)).to eq([ [ stocks[0], 5 ], [ stocks[1], 2 ] ])
  end

  it "uses no-expiry lots last" do
    product, stocks = build_product_with_lots([
      { quantity: 5, expiry_date: nil },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-003", product: product, quantity: 7)

    expect(plan_takes(order, product)).to eq([ [ stocks[1], 5 ], [ stocks[0], 2 ] ])
  end

  it "excludes the expired quantity from allocation" do
    product, stocks = build_product_with_lots([
      { quantity: 10, expiry_date: Date.new(2026, 12, 1), expired_quantity: 10 },
      { quantity: 5, expiry_date: nil }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-004", product: product, quantity: 5)

    expect(plan_takes(order, product)).to eq([ [ stocks[1], 5 ] ])

    big_order = create_order_with_line(order_number: "ORD-FEFO-005", product: product, quantity: 6)
    expect {
      OrderAllocator.new(big_order, warehouse: warehouses(:main)).allocate!
    }.to raise_error(OrderAllocator::InsufficientStock)
  end

  it "creates allocations per lot in FEFO order" do
    product, stocks = build_product_with_lots([
      { quantity: 5, expiry_date: Date.new(2027, 6, 30) },
      { quantity: 5, expiry_date: Date.new(2027, 3, 31) }
    ])
    order = create_order_with_line(order_number: "ORD-FEFO-006", product: product, quantity: 7)

    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!

    allocations = order.allocations.order(:id)
    expect(allocations.map { |a| [ a.stock, a.quantity ] })
      .to eq([ [ stocks[1], 5 ], [ stocks[0], 2 ] ])
    expect(stocks[1].reload.allocated_quantity).to eq(5)
    expect(stocks[0].reload.allocated_quantity).to eq(2)
  end
end
