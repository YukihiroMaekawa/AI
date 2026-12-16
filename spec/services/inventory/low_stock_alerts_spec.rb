# frozen_string_literal: true

require "rails_helper"

# 在庫アラートの判定（Inventory::LowStockAlerts）。
# 判定は「全倉庫合計の未引当数（在庫数 − 引当済み数。期限切れ分を含む）が
# 下限数を下回るか」で、未引当数は product_variant_stocks（SKU×倉庫の集計）から取る。
RSpec.describe Inventory::LowStockAlerts do
  it "product without threshold never alerts" do
    create_stocked_product(code: "LS-NONE", quantity: 0)
    expect(described_class.all).to be_empty
    expect(described_class.count).to eq(0)
  end

  it "alerts when total unallocated quantity is below threshold" do
    stocked = create_stocked_product(code: "LS-LOW", quantity: 3, low_stock_threshold: 5)
    product = stocked[:product]

    alerts = described_class.all
    expect(alerts.size).to eq(1)
    expect(alerts.first[:product_variant]).to eq(product)
    expect(alerts.first[:unallocated_quantity]).to eq(3)
    expect(described_class.count).to eq(1)
  end

  it "does not alert when unallocated quantity reaches the threshold" do
    create_stocked_product(code: "LS-OK", quantity: 5, low_stock_threshold: 5)
    expect(described_class.all).to be_empty
  end

  it "allocated quantity reduces the unallocated quantity for the judgment" do
    stocked = create_stocked_product(code: "LS-ALLOC", quantity: 10, allocated_quantity: 4,
                                     low_stock_threshold: 7)
    product = stocked[:product]

    # 在庫10 − 引当済4 = 未引当6 < 下限7 なのでアラート
    alerts = described_class.all
    expect(alerts.size).to eq(1)
    expect(alerts.first[:unallocated_quantity]).to eq(6)

    product.product_registry.update!(low_stock_threshold: 6)
    expect(described_class.all).to be_empty
  end

  it "sums unallocated quantity across warehouses" do
    first = create_stocked_product(code: "LS-MULTI", quantity: 2, low_stock_threshold: 6)
    product = first[:product]
    # 別倉庫にも同じSKUの在庫を4個置く（合計で未引当6 = 下限6 に達する）
    warehouse = Warehouse.create!(code: "LS-WH2", name: "第2倉庫")
    location = Location.create!(warehouse: warehouse, code: "LS-L2", name: "第2ロケ")
    shelf = Shelf.create!(location: location, code: "LS-S2", name: "棚2")
    create_stocked_product(code: "LS-MULTI", quantity: 4, product: product, shelf: shelf)

    expect(described_class.all).to be_empty
  end

  it "product with threshold but no stock at all alerts with zero unallocated" do
    create_product(code: "LS-EMPTY", name: "在庫なし商品", category: "食品",
                   weight_grams: 100, packing_type: "small", low_stock_threshold: 1)
    expect(described_class.all.first[:unallocated_quantity]).to eq(0)
  end

  it "threshold of zero never alerts" do
    create_stocked_product(code: "LS-ZERO", quantity: 0, low_stock_threshold: 0)
    expect(described_class.all).to be_empty
  end

  it "alerts are ordered by SKU and exclude non-alerting products" do
    create_stocked_product(code: "LS-B", quantity: 1, low_stock_threshold: 2)
    create_stocked_product(code: "LS-A", quantity: 0, low_stock_threshold: 2)
    create_stocked_product(code: "LS-C", quantity: 10, low_stock_threshold: 2)

    alerts = described_class.all
    expect(alerts.map { |a| a[:product_variant].sku }).to eq(%w[LS-A LS-B])
  end

  it "limit caps the alerts from the head and count reports the total" do
    create_stocked_product(code: "LS-B", quantity: 1, low_stock_threshold: 2)
    create_stocked_product(code: "LS-A", quantity: 0, low_stock_threshold: 2)
    create_stocked_product(code: "LS-C", quantity: 10, low_stock_threshold: 2)

    alerts = described_class.all(limit: 1)
    expect(alerts.map { |a| a[:product_variant].sku }).to eq(%w[LS-A])
    expect(described_class.count).to eq(2)
  end

  it "count is zero when nothing alerts" do
    expect(described_class.count).to eq(0)
  end
end
