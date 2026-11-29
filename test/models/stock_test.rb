# frozen_string_literal: true

require "test_helper"

class StockTest < ActiveSupport::TestCase
  test "quantity cannot be below the allocated quantity" do
    stock = Stock.new(product: products(:one), shelf: shelves(:a002_001),
                      quantity: 3, allocated_quantity: 5)

    assert_not stock.valid?
    assert_includes stock.errors[:quantity].join, "引当済み数（5）以上にしてください"
  end

  test "quantity equal to the allocated quantity is valid" do
    stock = Stock.new(product: products(:one), shelf: shelves(:a002_001),
                      quantity: 5, allocated_quantity: 5)

    assert stock.valid?
  end
end
