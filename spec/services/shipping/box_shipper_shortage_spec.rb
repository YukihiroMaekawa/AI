# frozen_string_literal: true

require "rails_helper"

# 引当済み分を廃棄して在庫が不足した状態で出庫すると、
# 出庫登録で在庫不足エラーになる（廃棄の時点では止めない）
RSpec.describe "Shipping::BoxShipper shortage after disposal" do
  it "raises InsufficientStock with the numbers when allocated stock was disposed" do
    data = create_stocked_product(code: "SKU-SHP-DSP", quantity: 10)
    order = create_packed_order(order_number: "ORD-SHP-DSP-1", product: data[:product],
                                quantity: 10, warehouse: data[:warehouse], inspect: true)
    stock = data[:stock]
    expect(stock.reload.allocated_quantity).to eq(10)

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 4)
    expect(stock.reload.quantity).to eq(6)
    expect(stock.allocated_quantity).to eq(10)

    box = order.shipment_boxes.first
    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::InsufficientStock, /在庫数6、引当済み数10、出庫数10/)

    expect(box.reload.status).to eq("packed")
    expect(order.reload.status).to eq("packed")
    expect(stock.reload.quantity).to eq(6)
    expect(stock.allocated_quantity).to eq(10)
  end

  it "ships normally when the disposal only touched unallocated stock" do
    data = create_stocked_product(code: "SKU-SHP-DSP2", quantity: 10)
    order = create_packed_order(order_number: "ORD-SHP-DSP-2", product: data[:product],
                                quantity: 6, warehouse: data[:warehouse], inspect: true)
    stock = data[:stock]

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 4)
    expect(stock.reload.quantity).to eq(6)

    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call

    expect(box.reload.status).to eq("shipped")
    expect(stock.reload.quantity).to eq(0)
    expect(stock.allocated_quantity).to eq(0)
  end
end
