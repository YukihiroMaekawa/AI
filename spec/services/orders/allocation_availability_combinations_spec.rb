# frozen_string_literal: true

require "rails_helper"

# 一覧用集計の複合条件（C2相当）: 期限切れ数の差引と、ロット単位の
# 引当可能数 0丸めが、注文ごとの plans と一致することを固定する。
# 基本の一致検証は allocation_availability_spec が担う。
RSpec.describe "Orders::AllocationAvailability combinations" do
  before do
    @warehouse = warehouses(:main)
  end

  def plans_summary(order)
    plans = Orders::OrderAllocator.new(order, warehouse: @warehouse).plans
    { total_available: plans.sum { |p| p[:total_available] },
      sufficient: plans.all? { |p| p[:sufficient] } }
  end

  it "expired quantities reduce the totals, matching plans" do
    product = create_stocked_product(code: "AVC-001", quantity: 10,
                                     shelf: shelves(:a001_001), name: "集計商品（期限切れ）")[:product]
    Stock.find_by!(product_variant: product, shelf: shelves(:a001_001)).update!(expired_quantity: 4)
    create_stocked_product(code: "AVC-001", quantity: 5, shelf: shelves(:a001_002), product: product)
    # 合計 = (10 - 4) + 5 = 11

    orders = [ create_order_with_lines(lines: [ [ product, 11 ] ]), create_order_with_lines(lines: [ [ product, 12 ] ]) ]
    summaries = Orders::AllocationAvailability.summaries(orders, warehouse: @warehouse)

    orders.each do |order|
      expect(summaries[order.id]).to eq(plans_summary(order))
    end
    expect(summaries[orders[0].id]).to eq({ total_available: 11, sufficient: true })
    expect(summaries[orders[1].id]).to eq({ total_available: 11, sufficient: false })
  end

  it "a lot whose deductions exceed its quantity contributes zero, not a negative" do
    product = create_stocked_product(code: "AVC-002", quantity: 5, allocated_quantity: 4,
                                     shelf: shelves(:a001_001), name: "集計商品（丸め）")[:product]
    Stock.find_by!(product_variant: product, shelf: shelves(:a001_001)).update!(expired_quantity: 3)
    create_stocked_product(code: "AVC-002", quantity: 5, shelf: shelves(:a001_002), product: product)
    # 棚001は 5 - 4 - 3 = -2 → 0。合計は 0 + 5 = 5（総和で丸めると 3 になり食い違う）

    orders = [ create_order_with_lines(lines: [ [ product, 5 ] ]), create_order_with_lines(lines: [ [ product, 6 ] ]) ]
    summaries = Orders::AllocationAvailability.summaries(orders, warehouse: @warehouse)

    orders.each do |order|
      expect(summaries[order.id]).to eq(plans_summary(order))
    end
    expect(summaries[orders[0].id]).to eq({ total_available: 5, sufficient: true })
    expect(summaries[orders[1].id]).to eq({ total_available: 5, sufficient: false })
  end
end
