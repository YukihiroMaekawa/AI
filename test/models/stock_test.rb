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

  test "validation does not raise when quantity or allocated quantity is nil" do
    stock = Stock.new(product: products(:one), shelf: shelves(:a002_001),
                      quantity: nil, allocated_quantity: 0)
    assert_not stock.valid?
    assert stock.errors[:quantity].present?

    stock = Stock.new(product: products(:one), shelf: shelves(:a002_001),
                      quantity: 5, allocated_quantity: nil)
    assert_not stock.valid?
    assert stock.errors[:allocated_quantity].present?
  end

  test "changing the product fires stock.updated webhook" do
    Webhook.create!(name: "在庫連携", url: "https://example.com/hook", events: %w[stock.updated])
    stock = stocks(:a_001)

    assert_difference "WebhookDelivery.count", 1 do
      stock.update!(product: products(:two))
    end
    assert_equal "stock.updated", WebhookDelivery.last.event
  end

  test "touching a stock does not fire stock.updated webhook" do
    Webhook.create!(name: "在庫連携", url: "https://example.com/hook", events: %w[stock.updated])

    assert_no_difference "WebhookDelivery.count" do
      stocks(:a_001).touch
    end
  end
end
