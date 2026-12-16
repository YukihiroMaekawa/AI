# frozen_string_literal: true

require "rails_helper"

# 在庫の複合条件（C2相当）: 引当可能数の内訳（在庫数 − 引当済み数 − 期限切れ数）
# と 0 丸め、ロット番号の自動採番と事前設定の優先を固定する。
RSpec.describe "Stock combinations" do
  def build_stock(quantity:, allocated_quantity: 0, expired_quantity: 0)
    data = create_stocked_product(code: "SKU-STC-#{SecureRandom.hex(2).upcase}",
                                  quantity: quantity, allocated_quantity: allocated_quantity)
    data[:stock].update!(expired_quantity: expired_quantity)
    data[:stock]
  end

  it "allocatable quantity subtracts both allocated and expired quantities" do
    stock = build_stock(quantity: 10, allocated_quantity: 3, expired_quantity: 4)

    expect(stock.available_quantity).to eq(7)
    expect(stock.allocatable_quantity).to eq(3)
  end

  it "allocatable quantity is floored at zero when deductions exceed the quantity" do
    stock = build_stock(quantity: 5, allocated_quantity: 4, expired_quantity: 3)

    expect(stock.available_quantity).to eq(1)
    expect(stock.allocatable_quantity).to eq(0)
  end

  it "keeps a lot number that was set before creation instead of assigning a new one" do
    data = create_stocked_product(code: "SKU-STC-LOT", quantity: 3)
    stock = Stock.create!(product_variant: data[:product], shelf: shelves(:a001_001), quantity: 2,
                          lot_number: "LOT-PRESET-001")

    expect(stock.reload.lot_number).to eq("LOT-PRESET-001")
  end
end
