# frozen_string_literal: true

require "rails_helper"

RSpec.describe Stock do
  it "quantity cannot be below the allocated quantity" do
    stock = Stock.new(product_variant: product_variants(:one), shelf: shelves(:a002_001),
                      quantity: 3, allocated_quantity: 5)

    expect(stock.valid?).to be_falsey
    expect(stock.errors[:quantity].join).to include("引当済み数（5）以上にしてください")
  end

  it "quantity equal to the allocated quantity is valid" do
    stock = Stock.new(product_variant: product_variants(:one), shelf: shelves(:a002_001),
                      quantity: 5, allocated_quantity: 5)

    expect(stock.valid?).to be_truthy
  end

  it "validation does not raise when quantity or allocated quantity is nil" do
    stock = Stock.new(product_variant: product_variants(:one), shelf: shelves(:a002_001),
                      quantity: nil, allocated_quantity: 0)
    expect(stock.valid?).to be_falsey
    expect(stock.errors[:quantity]).to be_present

    stock = Stock.new(product_variant: product_variants(:one), shelf: shelves(:a002_001),
                      quantity: 5, allocated_quantity: nil)
    expect(stock.valid?).to be_falsey
    expect(stock.errors[:allocated_quantity]).to be_present
  end

  it "changing the SKU fires stock.updated webhook" do
    Webhook.create!(name: "在庫連携", url: "https://example.com/hook", events: %w[stock.updated])
    stock = stocks(:a_001)

    expect {
      stock.update!(product_variant: product_variants(:two))
    }.to change { WebhookDelivery.count }.by(1)
    expect(WebhookDelivery.last.event).to eq("stock.updated")
  end

  it "allocatable_totals_by_product_variant sums per-lot allocatable quantities by SKU" do
    product = create_product(code: "SKU-ALLOC", name: "集計用商品", category: "食品",
                              weight_grams: 100, packing_type: "small")
    Stock.create!(product_variant: product, shelf: shelves(:a001_001),
                  quantity: 10, allocated_quantity: 3, expired_quantity: 2)
    # ロットごとに0で丸める（5 - 5 - 3 はマイナスにならず0）
    Stock.create!(product_variant: product, shelf: shelves(:a001_002),
                  quantity: 5, allocated_quantity: 5, expired_quantity: 3)

    totals = Stock.allocatable_totals_by_product_variant

    expect(totals[product.id]).to eq(5)
    expect(totals[-1]).to eq(0)
  end

  it "allocatable_totals_by_product_variant can be scoped to given SKUs" do
    product = create_product(code: "SKU-ALLOC-SCOPED", name: "絞り込み用商品", category: "食品",
                              weight_grams: 100, packing_type: "small")
    Stock.create!(product_variant: product, shelf: shelves(:a001_001),
                  quantity: 10, allocated_quantity: 3, expired_quantity: 2)

    totals = Stock.allocatable_totals_by_product_variant(product_variant_ids: [ product.id ])

    expect(totals).to eq(product.id => 5)
    expect(totals[-1]).to eq(0)
  end

  it "touching a stock does not fire stock.updated webhook" do
    Webhook.create!(name: "在庫連携", url: "https://example.com/hook", events: %w[stock.updated])

    expect {
      stocks(:a_001).touch
    }.not_to change { WebhookDelivery.count }
  end
end
