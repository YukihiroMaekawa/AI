# frozen_string_literal: true

require "test_helper"

class ProductStockTest < ActiveSupport::TestCase
  def build_stock(quantity:)
    product = Product.create!(code: "PS-001", name: "集計テスト商品", category: "テスト",
                              weight_grams: 100, packing_type: "small")
    shelf = shelves(:a001_001)
    stock = Stock.create!(product: product, shelf: shelf, quantity: quantity)
    [ product, stock ]
  end

  def build_order(product, quantity)
    create_order_with_line(
      order_number: "ORD-PS-#{SecureRandom.hex(3).upcase}", product: product, quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  test "product stock syncs when a shelf stock is created, updated and destroyed" do
    product, stock = build_stock(quantity: 10)
    summary = ProductStock.find_by!(product: product)
    assert_equal 10, summary.quantity
    assert_equal 0, summary.allocated_quantity

    stock.update!(quantity: 14)
    assert_equal 14, summary.reload.quantity

    stock.destroy!
    assert_equal 0, summary.reload.quantity
  end

  test "allocation raises allocated quantities on both levels and release reverts them" do
    product, stock = build_stock(quantity: 10)
    order = build_order(product, 2)

    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    assert_equal 2, stock.reload.allocated_quantity
    assert_equal 8, stock.available_quantity
    summary = ProductStock.find_by!(product: product)
    assert_equal 10, summary.quantity
    assert_equal 2, summary.allocated_quantity
    assert_equal 8, summary.available_quantity

    OrderAllocator.new(order.reload).release!
    assert_equal 0, stock.reload.allocated_quantity
    assert_equal 0, ProductStock.find_by!(product: product).allocated_quantity
  end

  test "shipping turns stock 10 / allocated 2 into stock 8 / allocated 0 on both levels" do
    product, stock = build_stock(quantity: 10)
    order = build_order(product, 2)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.allocations.update_all(inspected_at: Time.current)

    BoxShipper.new(order.reload.shipment_boxes.first).ship!

    assert_equal 8, stock.reload.quantity
    assert_equal 0, stock.allocated_quantity
    summary = ProductStock.find_by!(product: product)
    assert_equal 8, summary.quantity
    assert_equal 0, summary.allocated_quantity
  end

  test "stock quantity cannot be lowered below its allocated quantity" do
    _product, stock = build_stock(quantity: 10)
    stock.update!(allocated_quantity: 2)
    assert_not stock.update(quantity: 1)
    assert stock.errors[:quantity].present?
    assert stock.update(quantity: 2)
  end
end
