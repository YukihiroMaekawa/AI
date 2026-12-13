# frozen_string_literal: true

require "rails_helper"

# 期限切れ数の再計算: 期限を過ぎたロットの残数を期限切れ数に記録する
RSpec.describe Inventory::ExpiredStockRefresher do
  def create_stock(expiry_date:, quantity: 10, expired_quantity: 0)
    data = create_stocked_product(code: "SKU-EXP-#{SecureRandom.hex(2).upcase}", quantity: quantity)
    data[:stock].update!(expiry_date: expiry_date, expired_quantity: expired_quantity)
    data[:stock]
  end

  it "records the remaining quantity of lots past their expiry date" do
    travel_to Date.new(2026, 12, 10) do
      stock = create_stock(expiry_date: Date.new(2026, 12, 9), quantity: 7)

      Inventory::ExpiredStockRefresher.call

      expect(stock.reload.expired_quantity).to eq(7)
      expect(stock.quantity).to eq(7)
    end
  end

  it "does not touch lots expiring today, later, or without an expiry date" do
    travel_to Date.new(2026, 12, 10) do
      today = create_stock(expiry_date: Date.new(2026, 12, 10))
      future = create_stock(expiry_date: Date.new(2027, 1, 1))
      no_expiry = create_stock(expiry_date: nil)

      Inventory::ExpiredStockRefresher.call

      expect(today.reload.expired_quantity).to eq(0)
      expect(future.reload.expired_quantity).to eq(0)
      expect(no_expiry.reload.expired_quantity).to eq(0)
    end
  end

  it "clears the expired quantity when the expiry date is extended into the future" do
    travel_to Date.new(2026, 12, 10) do
      stock = create_stock(expiry_date: Date.new(2026, 12, 9), expired_quantity: 10)
      stock.update!(expiry_date: Date.new(2027, 6, 30))

      Inventory::ExpiredStockRefresher.call

      expect(stock.reload.expired_quantity).to eq(0)
    end
  end

  it "tracks quantity changes of expired lots and is idempotent" do
    travel_to Date.new(2026, 12, 10) do
      stock = create_stock(expiry_date: Date.new(2026, 12, 1), quantity: 10)

      Inventory::ExpiredStockRefresher.call
      expect(stock.reload.expired_quantity).to eq(10)

      stock.update!(quantity: 6)
      Inventory::ExpiredStockRefresher.call
      expect(stock.reload.expired_quantity).to eq(6)

      expect { Inventory::ExpiredStockRefresher.call }.not_to change { stock.reload.updated_at }
    end
  end

  it "accepts an explicit reference date" do
    stock = create_stock(expiry_date: Date.new(2026, 12, 9), quantity: 4)

    Inventory::ExpiredStockRefresher.call(today: Date.new(2026, 12, 9))
    expect(stock.reload.expired_quantity).to eq(0)

    Inventory::ExpiredStockRefresher.call(today: Date.new(2026, 12, 10))
    expect(stock.reload.expired_quantity).to eq(4)
  end
end
