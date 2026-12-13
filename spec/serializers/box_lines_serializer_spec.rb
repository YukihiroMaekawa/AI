# frozen_string_literal: true

require "rails_helper"

# 箱明細シリアライザ（BoxLinesSerializer）。
# 数量は引当数量ではなく箱内数量になり、ブロックを渡したときだけ項目が追加される。
RSpec.describe BoxLinesSerializer do
  before do
    product = Product.create!(code: "BLS-001", name: "箱明細商品", category: "テスト",
                              weight_grams: 100, packing_type: "small", volume_rate: 20)
    create_stocked_product(code: product.code, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    order = create_order_with_line(
      order_number: "ORD-BLS-001", product: product, quantity: 6,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    @box = order.shipment_boxes.ordered.first # 6個の引当が 5 + 1 の2箱に分かれる
  end

  it "lines without a block carry the box quantity and only the base keys" do
    lines = BoxLinesSerializer.new(@box).lines

    expect(lines.size).to eq(1)
    expect(lines.first[:quantity]).to eq(5) # 引当数量6ではなく箱内数量5
    expect(lines.first.keys.sort_by(&:to_s)).to eq(%i[location_label quantity shelf_label])
  end

  it "lines with a block merge the block result into each line" do
    lines = BoxLinesSerializer.new(@box).lines { |_item, alloc, _serializer|
      { allocation_quantity: alloc.quantity }
    }

    expect(lines.first[:quantity]).to eq(5)
    expect(lines.first[:allocation_quantity]).to eq(6)
  end
end
