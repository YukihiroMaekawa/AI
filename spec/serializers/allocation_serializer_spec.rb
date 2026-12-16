# frozen_string_literal: true

require "rails_helper"

RSpec.describe AllocationSerializer do
  before do
    order = create_order_with_line(
      order_number: "ORD-SER-001", product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    @allocation = order.allocations.first
    @serializer = AllocationSerializer.new(@allocation)
  end

  it "labels come from stock, shelf and location" do
    expect(@serializer.location_label).to eq("A001 第1倉庫")
    expect(@serializer.shelf_label).to eq("棚001")
    expect(@serializer.sku).to eq("SKU-001")
    expect(@serializer.product_name).to eq("商品A")
    expect(@serializer.product_label).to include("SKU-001")
  end

  it "variant_label joins color and size on the server side" do
    @allocation.stock.product_variant.update!(color: "白", size: "100")

    expect(AllocationSerializer.new(@allocation).variant_label).to eq("白 100")
  end

  it "base hash has the shared keys" do
    base = @serializer.base
    expect(base[:location_label]).to eq("A001 第1倉庫")
    expect(base[:shelf_label]).to eq("棚001")
    expect(base[:quantity]).to eq(5)
  end

  it "inspected reflects inspected_at" do
    expect(@serializer.inspected).to eq(false)
    @allocation.update!(inspected_at: Time.current)
    expect(AllocationSerializer.new(@allocation).inspected).to eq(true)
  end
end
