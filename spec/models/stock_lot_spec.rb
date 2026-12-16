# frozen_string_literal: true

require "rails_helper"

# ロット・賞味期限: 在庫は「商品 × 棚 × 賞味期限」で分かれ、
# ロット番号は作成時に自動採番される
RSpec.describe "Stock lot and expiry" do
  it "assigns a lot number automatically on create" do
    stock = Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 3)

    expect(stock.lot_number).to eq(Inventory::LotNumber.for_stock(stock))
    expect(stock.lot_number).to be_present
  end

  it "allows the same product and shelf with different expiry dates as separate lots" do
    Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 3,
                  expiry_date: Date.new(2027, 3, 31))
    Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 4,
                  expiry_date: Date.new(2027, 6, 30))

    stocks = Stock.where(product_variant: product_variants(:one), shelf: shelves(:a002_001))
    expect(stocks.count).to eq(2)
    expect(stocks.map(&:lot_number).uniq.count).to eq(2)
  end

  it "rejects a duplicate lot for the same product, shelf and expiry date" do
    Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 3,
                  expiry_date: Date.new(2027, 3, 31))
    duplicate = Stock.new(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 1,
                          expiry_date: Date.new(2027, 3, 31))

    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:shelf_id]).to be_present
  end

  it "rejects a second no-expiry lot for the same product and shelf" do
    duplicate = Stock.new(product_variant: product_variants(:one), shelf: shelves(:a001_001), quantity: 1)

    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:shelf_id]).to be_present
  end

  it "excludes the expired quantity from the allocatable quantity" do
    stock = Stock.new(quantity: 10, allocated_quantity: 3, expired_quantity: 4)
    expect(stock.allocatable_quantity).to eq(3)
    expect(stock.available_quantity).to eq(7)
  end

  it "floors the allocatable quantity at zero when expired quantity eats the available" do
    stock = Stock.new(quantity: 5, allocated_quantity: 3, expired_quantity: 4)
    expect(stock.allocatable_quantity).to eq(0)
  end

  describe "#expired?" do
    it "is true only when the expiry date is before today" do
      travel_to Date.new(2026, 12, 10) do
        expect(Stock.new(expiry_date: Date.new(2026, 12, 9))).to be_expired
        expect(Stock.new(expiry_date: Date.new(2026, 12, 10))).not_to be_expired
        expect(Stock.new(expiry_date: Date.new(2026, 12, 11))).not_to be_expired
        expect(Stock.new(expiry_date: nil)).not_to be_expired
      end
    end
  end

  describe ".expired / .not_expired" do
    it "splits lots by whether the expiry date is before the given date" do
      today = Date.new(2026, 12, 10)
      past = Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 1,
                           expiry_date: Date.new(2026, 12, 9))
      Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 1,
                    expiry_date: Date.new(2026, 12, 10))

      expect(Stock.expired(today)).to eq([ past ])
      expect(Stock.not_expired(today)).not_to include(past)
      expect(Stock.not_expired(today)).to include(stocks(:a_001))
    end
  end

  describe ".lot_for" do
    it "finds the lot by product, shelf and expiry date" do
      stock = Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a002_001), quantity: 1,
                            expiry_date: Date.new(2027, 3, 31))

      expect(Stock.lot_for(product_variant_id: product_variants(:one).id, shelf_id: shelves(:a002_001).id,
                           expiry_date: Date.new(2027, 3, 31))).to eq(stock)
      expect(Stock.lot_for(product_variant_id: product_variants(:one).id, shelf_id: shelves(:a002_001).id,
                           expiry_date: Date.new(2027, 6, 30))).to be_nil
      expect(Stock.lot_for(product_variant_id: product_variants(:one).id, shelf_id: shelves(:a001_001).id,
                           expiry_date: nil)).to eq(stocks(:a_001))
    end
  end

  it "changing the expiry date fires stock.updated webhook but refreshing expired quantity does not" do
    Webhook.create!(name: "在庫連携", url: "https://example.com/hook", events: %w[stock.updated])
    stock = stocks(:a_001)

    expect {
      stock.update!(expiry_date: Date.new(2027, 3, 31))
    }.to change { WebhookDelivery.count }.by(1)

    expect {
      stock.update!(expired_quantity: 5)
    }.not_to change { WebhookDelivery.count }
  end
end
