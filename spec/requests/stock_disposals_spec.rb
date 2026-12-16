# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock disposals" do
  it "new shows the stock info and the reason options with the expiry flag" do
    stock = stocks(:a_001)
    stock.update!(expiry_date: Date.new(2027, 3, 31), expired_quantity: 4)

    get new_stock_disposal_path(stock)

    expect(response).to have_http_status(:success)
    expect(response.body).to include(stock.lot_number)
    expect(response.body).to include("2027-03-31")
    expect(response.body).to include('"expired_quantity":4')
    expect(response.body).to include('"expired":true')
    expect(response.body).to include('"expired":false')
  end

  it "creates a disposal, reduces the stock and redirects to the stock list" do
    stock = stocks(:a_001)

    expect {
      post stock_disposal_path(stock), params: { stock_disposal: {
        disposal_reason_id: disposal_reasons(:damaged).id, quantity: 3
      } }
    }.to change { StockDisposal.count }.by(1)
    expect(response).to redirect_to(stocks_path)
    expect(stock.reload.quantity).to eq(7)
  end

  it "rejects disposal above the expired quantity for the expiry reason and changes nothing" do
    stock = stocks(:a_001)
    stock.update!(expiry_date: Date.new(2026, 12, 1), expired_quantity: 2)

    expect {
      post stock_disposal_path(stock), params: { stock_disposal: {
        disposal_reason_id: disposal_reasons(:expired).id, quantity: 3
      } }
    }.not_to change { StockDisposal.count }
    expect(response).to redirect_to(new_stock_disposal_path(stock))
    expect(stock.reload.quantity).to eq(10)
  end

  it "rejects disposal without a reason" do
    stock = stocks(:a_001)

    expect {
      post stock_disposal_path(stock), params: { stock_disposal: {
        disposal_reason_id: "", quantity: 1
      } }
    }.not_to change { StockDisposal.count }
    expect(response).to redirect_to(new_stock_disposal_path(stock))
  end

  it "index of stocks exposes lot number, expiry date and expired quantity per row" do
    stocks(:a_001).update!(expiry_date: Date.new(2027, 3, 31), expired_quantity: 2)

    get stocks_path

    rows = inertia_props.fetch("groups").flat_map { |group| group.fetch("stocks") }
    row = rows.find { |stock| stock["id"] == stocks(:a_001).id }
    expect(row).to include(
      "lot_number" => "LOT-20260101-000001",
      "expiry_date" => "2027-03-31",
      "expired_quantity" => 2
    )
    # 賞味期限未設定のロットは null で出る
    other = rows.find { |stock| stock["id"] == stocks(:a_002).id }
    expect(other.fetch("expiry_date")).to be_nil
  end

  it "create with an expiry date registers a separate lot, and edit updates quantity and expiry" do
    expect {
      post stocks_path, params: { stock: {
        product_variant_id: product_variants(:one).id, shelf_id: shelves(:a001_001).id,
        quantity: 6, expiry_date: "2027-03-31"
      } }
    }.to change { Stock.count }.by(1)
    lot = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001),
                         expiry_date: Date.new(2027, 3, 31))
    expect(lot.quantity).to eq(6)
    expect(lot.lot_number).to be_present

    patch stock_path(lot), params: { stock: { quantity: 8, expiry_date: "2027-04-30" } }
    expect(lot.reload.quantity).to eq(8)
    expect(lot.expiry_date).to eq(Date.new(2027, 4, 30))
  end
end
