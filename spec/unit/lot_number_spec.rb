# frozen_string_literal: true

require_relative "unit_helper"

# ロット番号の採番ルールの定義そのものを固定する。
# 在庫は id と created_at だけを使うので、モデルではなく最小のダブルで代用する。
RSpec.describe Inventory::LotNumber do
  let(:stock_class) { Data.define(:id, :created_at) }

  it "builds the number from the creation date and the stock id" do
    stock = stock_class.new(id: 7, created_at: Time.zone.local(2026, 12, 1, 10, 30))

    expect(Inventory::LotNumber.for_stock(stock)).to eq("LOT-20261201-000007")
  end

  it "pads the id to six digits and truncates beyond six digits" do
    stock = stock_class.new(id: 42, created_at: Time.zone.local(2027, 3, 5))
    expect(Inventory::LotNumber.for_stock(stock)).to eq("LOT-20270305-000042")

    stock = stock_class.new(id: 1_234_567, created_at: Time.zone.local(2027, 3, 5))
    expect(Inventory::LotNumber.for_stock(stock)).to eq("LOT-20270305-234567")
  end
end
