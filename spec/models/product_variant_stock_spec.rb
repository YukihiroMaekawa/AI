# frozen_string_literal: true

require "rails_helper"

RSpec.describe ProductVariantStock do
  def build_stock(quantity:)
    stocked = create_stocked_product(code: "PS-001", quantity: quantity,
                                     shelf: shelves(:a001_001), name: "集計テスト商品")
    [ stocked[:product], stocked[:stock] ]
  end

  def build_order(product, quantity)
    create_order_with_line(
      order_number: "ORD-PS-#{SecureRandom.hex(3).upcase}", product: product, quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "product stock syncs when a shelf stock is created, updated and destroyed" do
    product, stock = build_stock(quantity: 10)
    summary = ProductVariantStock.find_by!(product_variant: product)
    expect(summary.quantity).to eq(10)
    expect(summary.allocated_quantity).to eq(0)

    stock.update!(quantity: 14)
    expect(summary.reload.quantity).to eq(14)

    stock.destroy!
    expect(summary.reload.quantity).to eq(0)
  end

  it "allocation raises allocated quantities on both levels and release reverts them" do
    product, stock = build_stock(quantity: 10)
    order = build_order(product, 2)

    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    expect(stock.reload.allocated_quantity).to eq(2)
    expect(stock.available_quantity).to eq(8)
    summary = ProductVariantStock.find_by!(product_variant: product)
    expect(summary.quantity).to eq(10)
    expect(summary.allocated_quantity).to eq(2)
    expect(summary.available_quantity).to eq(8)

    Orders::OrderAllocator::Release.new(order.reload).call
    expect(stock.reload.allocated_quantity).to eq(0)
    expect(ProductVariantStock.find_by!(product_variant: product).allocated_quantity).to eq(0)
  end

  it "shipping turns stock 10 / allocated 2 into stock 8 / allocated 0 on both levels" do
    product, stock = build_stock(quantity: 10)
    order = build_order(product, 2)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)

    Shipping::BoxShipper.new(order.reload.shipment_boxes.first).call

    expect(stock.reload.quantity).to eq(8)
    expect(stock.allocated_quantity).to eq(0)
    summary = ProductVariantStock.find_by!(product_variant: product)
    expect(summary.quantity).to eq(8)
    expect(summary.allocated_quantity).to eq(0)
  end

  it "stock quantity cannot be lowered below its allocated quantity" do
    _product, stock = build_stock(quantity: 10)
    stock.update!(allocated_quantity: 2)
    expect(stock.update(quantity: 1)).to be_falsey
    expect(stock.errors[:quantity]).to be_present
    expect(stock.update(quantity: 2)).to be_truthy
  end
end
