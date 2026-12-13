# frozen_string_literal: true

require "rails_helper"

# 廃棄の複合条件（C2相当）: 理由（期限切れ／その他）× 数量（上限未満・ちょうど・
# 超過）× 引当済みの有無の組み合わせを固定する。
# 単独条件の検証は stock_disposer_spec が担う。
RSpec.describe "Inventory::StockDisposer combinations" do
  def build_stock(quantity:, allocated_quantity: 0, expired_quantity: 0, expiry_date: nil)
    data = create_stocked_product(code: "SKU-DSC-#{SecureRandom.hex(2).upcase}",
                                  quantity: quantity, allocated_quantity: allocated_quantity)
    data[:stock].update!(expired_quantity: expired_quantity, expiry_date: expiry_date)
    data[:stock]
  end

  it "disposes part of the expired quantity for the expiry reason" do
    stock = build_stock(quantity: 10, expired_quantity: 6, expiry_date: Date.new(2026, 12, 1))

    disposal = Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:expired), quantity: 4)

    expect(disposal.quantity).to eq(4)
    expect(stock.reload.quantity).to eq(6)
    expect(stock.expired_quantity).to eq(2)
  end

  it "rejects any disposal for the expiry reason when nothing has expired" do
    stock = build_stock(quantity: 10, expired_quantity: 0, expiry_date: Date.new(2027, 12, 1))

    expect {
      Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:expired), quantity: 1)
    }.to raise_error(Inventory::StockDisposer::ExceedsDisposable, /期限切れ数（0個）まで/)
    expect(stock.reload.quantity).to eq(10)
    expect(StockDisposal.count).to eq(0)
  end

  it "expiry disposal may cut into the allocated portion, leaving the allocation untouched" do
    stock = build_stock(quantity: 10, allocated_quantity: 8, expired_quantity: 5,
                        expiry_date: Date.new(2026, 12, 1))

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:expired), quantity: 5)

    stock.reload
    expect(stock.quantity).to eq(5) # 引当済み数 8 を下回る
    expect(stock.expired_quantity).to eq(0)
    expect(stock.allocated_quantity).to eq(8)
    expect(stock).to be_valid
  end

  it "disposes exactly the full quantity for a non-expiry reason (limit boundary)" do
    stock = build_stock(quantity: 10)

    disposal = Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 10)

    expect(disposal.quantity).to eq(10)
    expect(stock.reload.quantity).to eq(0)
  end

  it "rejects a negative quantity" do
    stock = build_stock(quantity: 10)

    expect {
      Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: -3)
    }.to raise_error(Inventory::StockDisposer::InvalidQuantity)
    expect(stock.reload.quantity).to eq(10)
  end
end
