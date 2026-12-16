# frozen_string_literal: true

require "rails_helper"

# 在庫の廃棄: 理由ごとの上限、引当済み分の廃棄、履歴と集計の追随
RSpec.describe Inventory::StockDisposer do
  def build_stock(quantity:, allocated_quantity: 0, expired_quantity: 0, expiry_date: nil)
    data = create_stocked_product(code: "SKU-DSP-#{SecureRandom.hex(2).upcase}",
                                  quantity: quantity, allocated_quantity: allocated_quantity)
    data[:stock].update!(expired_quantity: expired_quantity, expiry_date: expiry_date)
    data[:stock]
  end

  it "disposes within the stock quantity for a non-expiry reason and records history" do
    stock = build_stock(quantity: 10)

    disposal = Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 4)

    expect(stock.reload.quantity).to eq(6)
    expect(disposal.stock).to eq(stock)
    expect(disposal.disposal_reason).to eq(disposal_reasons(:damaged))
    expect(disposal.quantity).to eq(4)
    expect(disposal.created_at).to be_present
  end

  it "rejects quantities above the stock quantity for a non-expiry reason" do
    stock = build_stock(quantity: 5)

    expect {
      Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 6)
    }.to raise_error(Inventory::StockDisposer::ExceedsDisposable, /在庫数（5個）まで/)
    expect(stock.reload.quantity).to eq(5)
    expect(StockDisposal.count).to eq(0)
  end

  it "caps disposal at the expired quantity for the expiry reason" do
    stock = build_stock(quantity: 10, expired_quantity: 3, expiry_date: Date.new(2026, 12, 1))

    expect {
      Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:expired), quantity: 4)
    }.to raise_error(Inventory::StockDisposer::ExceedsDisposable, /期限切れ数（3個）まで/)
    expect(stock.reload.quantity).to eq(10)
  end

  it "reduces both quantity and expired quantity for the expiry reason" do
    stock = build_stock(quantity: 10, expired_quantity: 6, expiry_date: Date.new(2026, 12, 1))

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:expired), quantity: 6)

    expect(stock.reload.quantity).to eq(4)
    expect(stock.expired_quantity).to eq(0)
  end

  it "judges the expiry cap by the reason code, not by its name" do
    # 名称を変更しても、コードが expired であれば期限切れ上限が効く
    reason = disposal_reasons(:expired)
    reason.update!(name: "賞味期限切れ（名称変更）")
    stock = build_stock(quantity: 10, expired_quantity: 2, expiry_date: Date.new(2026, 12, 1))

    expect {
      Inventory::StockDisposer.new(stock).call(reason: reason, quantity: 3)
    }.to raise_error(Inventory::StockDisposer::ExceedsDisposable)
  end

  it "can dispose allocated stock, leaving the allocation untouched" do
    stock = build_stock(quantity: 10, allocated_quantity: 8)

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 5)

    stock.reload
    expect(stock.quantity).to eq(5)
    expect(stock.allocated_quantity).to eq(8)
    expect(stock).to be_valid
  end

  it "clamps the expired quantity to the remaining quantity for other reasons" do
    stock = build_stock(quantity: 10, expired_quantity: 8, expiry_date: Date.new(2026, 12, 1))

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 5)

    expect(stock.reload.quantity).to eq(5)
    expect(stock.expired_quantity).to eq(5)
  end

  it "requires a reason and a positive integer quantity" do
    stock = build_stock(quantity: 10)

    expect {
      Inventory::StockDisposer.new(stock).call(reason: nil, quantity: 1)
    }.to raise_error(Inventory::StockDisposer::ReasonRequired)
    expect {
      Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 0)
    }.to raise_error(Inventory::StockDisposer::InvalidQuantity)
    expect {
      Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: "abc")
    }.to raise_error(Inventory::StockDisposer::InvalidQuantity)
  end

  it "accepts a string quantity and syncs the product stock totals" do
    stock = build_stock(quantity: 10)
    warehouse = stock.shelf.location.warehouse
    expect(ProductVariantStock.find_by!(product_variant: stock.product_variant, warehouse: warehouse).quantity).to eq(10)

    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: "3")

    expect(ProductVariantStock.find_by!(product_variant: stock.product_variant, warehouse: warehouse).quantity).to eq(7)
  end
end
