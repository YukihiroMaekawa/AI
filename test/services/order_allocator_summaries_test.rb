# frozen_string_literal: true

require "test_helper"

# 一覧用集計（availability_summaries）が、注文ごとに plans を実行した場合と
# 同じ total_available / sufficient を返すことを担保する。
class OrderAllocatorSummariesTest < ActiveSupport::TestCase
  setup do
    @warehouse = warehouses(:main)
    @p1 = Product.create!(code: "SUM-001", name: "集計商品1", category: "テスト",
                          weight_grams: 100, packing_type: "small")
    @p2 = Product.create!(code: "SUM-002", name: "集計商品2", category: "テスト",
                          weight_grams: 100, packing_type: "small")
    # P1: 棚001に 10-4=6、棚002に 5 → 合計11。P2: 棚001に 3 → 合計3
    Stock.create!(product: @p1, shelf: shelves(:a001_001), quantity: 10, allocated_quantity: 4)
    Stock.create!(product: @p1, shelf: shelves(:a001_002), quantity: 5)
    Stock.create!(product: @p2, shelf: shelves(:a001_001), quantity: 3)
  end

  def build_order(lines)
    order = Order.new(
      order_number: "ORD-SUM-#{SecureRandom.hex(3).upcase}",
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    lines.each { |product, qty| order.order_lines.build(product: product, quantity: qty) }
    order.save!
    order
  end

  def plans_summary(order)
    plans = OrderAllocator.new(order, warehouse: @warehouse).plans
    { total_available: plans.sum { |p| p[:total_available] },
      sufficient: plans.all? { |p| p[:sufficient] } }
  end

  test "summaries match per-order plans for sufficient and insufficient orders" do
    orders = [
      build_order([ [ @p1, 11 ] ]),               # ちょうど充足
      build_order([ [ @p1, 12 ] ]),               # P1不足
      build_order([ [ @p1, 5 ], [ @p2, 3 ] ]),    # 複数明細で充足
      build_order([ [ @p1, 5 ], [ @p2, 4 ] ])     # P2不足で全体不足
    ]

    summaries = OrderAllocator.availability_summaries(orders, warehouse: @warehouse)

    orders.each do |order|
      assert_equal plans_summary(order), summaries[order.id],
                   "注文 #{order.order_number} の集計が plans と一致しません"
    end
    assert_equal 11, summaries[orders[0].id][:total_available]
    assert_equal true, summaries[orders[0].id][:sufficient]
    assert_equal false, summaries[orders[1].id][:sufficient]
    assert_equal 14, summaries[orders[2].id][:total_available]
    assert_equal false, summaries[orders[3].id][:sufficient]
  end

  test "summaries with no warehouse are all zero and insufficient" do
    order = build_order([ [ @p1, 1 ] ])
    summaries = OrderAllocator.availability_summaries([ order ], warehouse: nil)
    assert_equal({ total_available: 0, sufficient: false }, summaries[order.id])
  end

  test "summaries for an empty list are empty" do
    assert_equal({}, OrderAllocator.availability_summaries([], warehouse: @warehouse))
  end
end
