# frozen_string_literal: true

require "rails_helper"

# 一覧用集計（Orders::AllocationAvailability.summaries）が、注文ごとに plans を実行した場合と
# 同じ total_available / sufficient を返すことを担保する。
RSpec.describe Orders::AllocationAvailability do
  before do
    @warehouse = warehouses(:main)
    # P1: 棚001に 10-4=6、棚002に 5 → 合計11。P2: 棚001に 3 → 合計3
    @p1 = create_stocked_product(code: "SUM-001", quantity: 10, allocated_quantity: 4,
                                 shelf: shelves(:a001_001), name: "集計商品1")[:product]
    create_stocked_product(code: "SUM-001", quantity: 5, shelf: shelves(:a001_002), product: @p1)
    @p2 = create_stocked_product(code: "SUM-002", quantity: 3,
                                 shelf: shelves(:a001_001), name: "集計商品2")[:product]
  end

  def plans_summary(order)
    plans = Orders::OrderAllocator.new(order, warehouse: @warehouse).plans
    { total_available: plans.sum { |p| p[:total_available] },
      sufficient: plans.all? { |p| p[:sufficient] } }
  end

  it "summaries match per-order plans for sufficient and insufficient orders" do
    orders = [
      create_order_with_lines(lines: [ [ @p1, 11 ] ]),               # ちょうど充足
      create_order_with_lines(lines: [ [ @p1, 12 ] ]),               # P1不足
      create_order_with_lines(lines: [ [ @p1, 5 ], [ @p2, 3 ] ]),    # 複数明細で充足
      create_order_with_lines(lines: [ [ @p1, 5 ], [ @p2, 4 ] ])     # P2不足で全体不足
    ]

    summaries = Orders::AllocationAvailability.summaries(orders, warehouse: @warehouse)

    orders.each do |order|
      expect(summaries[order.id]).to eq(plans_summary(order)),
                   "注文 #{order.order_number} の集計が plans と一致しません"
    end
    expect(summaries[orders[0].id][:total_available]).to eq(11)
    expect(summaries[orders[0].id][:sufficient]).to eq(true)
    expect(summaries[orders[1].id][:sufficient]).to eq(false)
    expect(summaries[orders[2].id][:total_available]).to eq(14)
    expect(summaries[orders[3].id][:sufficient]).to eq(false)
  end

  it "summaries with no warehouse are all zero and insufficient" do
    order = create_order_with_lines(lines: [ [ @p1, 1 ] ])
    summaries = Orders::AllocationAvailability.summaries([ order ], warehouse: nil)
    expect(summaries[order.id]).to eq({ total_available: 0, sufficient: false })
  end

  it "summaries for an empty list are empty" do
    expect(Orders::AllocationAvailability.summaries([], warehouse: @warehouse)).to eq({})
  end
end
