# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shipping::PickingListBuilder do
  # 箱明細を直接組み立てる（集計対象を正確に制御するため）
  def add_box_item(run:, stock:, quantity:, slip_number:, order_number:)
    order = create_order_with_line(order_number: order_number, product: stock.product_variant,
                                   quantity: quantity, status: "packed")
    allocation = Allocation.create!(order_line: order.order_lines.first, stock: stock,
                                    quantity: quantity)
    box = ShipmentBox.create!(order: order, packing_run: run, sequence: 1,
                              delivery_type: "normal", slip_number: slip_number,
                              status: "packed")
    ShipmentBoxItem.create!(shipment_box: box, allocation: allocation, quantity: quantity,
                            source_shelf: stock.shelf, source_expiry_date: stock.expiry_date)
  end

  # fixture の在庫（SKU×棚）と衝突しないよう、テスト専用の商品を作る
  def create_variant(code)
    create_product(code: code, name: "商品#{code}", category: "テスト",
                    weight_grams: 100, packing_type: "small")
  end

  def create_stock(product:, shelf:, expiry_date: nil, quantity: 100)
    Stock.create!(product_variant: product, shelf: shelf, quantity: quantity, expiry_date: expiry_date)
  end

  it "aggregates the same shelf, product and lot across slips with a slip breakdown" do
    run = PackingRun.create!
    stock = create_stock(product: product_variants(:one), shelf: shelves(:a001_001),
                         expiry_date: Date.new(2027, 6, 1))
    add_box_item(run: run, stock: stock, quantity: 3,
                 slip_number: "DSP-20261211-000002-01", order_number: "ORD-PICK-002")
    add_box_item(run: run, stock: stock, quantity: 2,
                 slip_number: "DSP-20261211-000001-01", order_number: "ORD-PICK-001")

    rows = described_class.new(run).rows

    expect(rows.size).to eq(1)
    row = rows.first
    expect(row[:shelf_label]).to eq(stock.shelf.full_label)
    expect(row[:sku]).to eq(product_variants(:one).sku)
    expect(row[:lot_number]).to eq(stock.lot_number)
    expect(row[:expiry_date]).to eq(Date.new(2027, 6, 1))
    expect(row[:total_quantity]).to eq(5)
    # 内訳は伝票番号順
    expect(row[:slips]).to eq([
      { slip_number: "DSP-20261211-000001-01", quantity: 2 },
      { slip_number: "DSP-20261211-000002-01", quantity: 3 }
    ])
  end

  it "keeps different lots of the same shelf and product in separate rows" do
    run = PackingRun.create!
    product = create_variant("PICK-LOT")
    early = create_stock(product: product, shelf: shelves(:a001_001),
                         expiry_date: Date.new(2027, 1, 1))
    late = create_stock(product: product, shelf: shelves(:a001_001),
                        expiry_date: Date.new(2027, 6, 1))
    no_expiry = create_stock(product: product, shelf: shelves(:a001_001))
    add_box_item(run: run, stock: no_expiry, quantity: 1,
                 slip_number: "DSP-PICK-L3", order_number: "ORD-PICK-L3")
    add_box_item(run: run, stock: late, quantity: 1,
                 slip_number: "DSP-PICK-L2", order_number: "ORD-PICK-L2")
    add_box_item(run: run, stock: early, quantity: 1,
                 slip_number: "DSP-PICK-L1", order_number: "ORD-PICK-L1")

    rows = described_class.new(run).rows

    expect(rows.map { |row| row[:expiry_date] })
      .to eq([ Date.new(2027, 1, 1), Date.new(2027, 6, 1), nil ])
    expect(rows.map { |row| row[:lot_number] })
      .to eq([ early.lot_number, late.lot_number, no_expiry.lot_number ])
  end

  it "sorts rows by location code then shelf code" do
    run = PackingRun.create!
    # わざと棚順と逆の順序で明細を作る
    product = create_variant("PICK-SORT")
    far = create_stock(product: product, shelf: shelves(:a002_001))
    near_second = create_stock(product: product, shelf: shelves(:a001_002))
    near_first = create_stock(product: product, shelf: shelves(:a001_001))
    add_box_item(run: run, stock: far, quantity: 1,
                 slip_number: "DSP-PICK-S3", order_number: "ORD-PICK-S3")
    add_box_item(run: run, stock: near_second, quantity: 1,
                 slip_number: "DSP-PICK-S2", order_number: "ORD-PICK-S2")
    add_box_item(run: run, stock: near_first, quantity: 1,
                 slip_number: "DSP-PICK-S1", order_number: "ORD-PICK-S1")

    rows = described_class.new(run).rows

    expect(rows.map { |row| [ row[:location_code], row[:shelf_code] ] })
      .to eq([ %w[A001 001], %w[A001 002], %w[A002 001] ])
  end

  it "only includes boxes of the given packing run and sums the total quantity" do
    run = PackingRun.create!
    other_run = PackingRun.create!
    stock = create_stock(product: create_variant("PICK-TOTAL"), shelf: shelves(:a001_001))
    add_box_item(run: run, stock: stock, quantity: 4,
                 slip_number: "DSP-PICK-T1", order_number: "ORD-PICK-T1")
    add_box_item(run: other_run, stock: stock, quantity: 9,
                 slip_number: "DSP-PICK-T2", order_number: "ORD-PICK-T2")

    builder = described_class.new(run)

    expect(builder.rows.sum { |row| row[:total_quantity] }).to eq(4)
    expect(builder.total_quantity).to eq(4)
  end

  it "returns no rows for a run without boxes" do
    builder = described_class.new(PackingRun.create!)

    expect(builder.rows).to eq([])
    expect(builder.total_quantity).to eq(0)
  end

  it "lists inserted items without stock location or lot data" do
    run = PackingRun.create!
    stock = create_stock(product: create_variant("PICK-INSERT-BASE"), shelf: shelves(:a001_001))
    box_item = add_box_item(run: run, stock: stock, quantity: 1,
                            slip_number: "DSP-PICK-INSERT", order_number: "ORD-PICK-INSERT")
    insert = create_product(code: "PICK-INSERT", insert_item: true)
    ShipmentBoxInsert.create!(shipment_box: box_item.shipment_box, order: box_item.shipment_box.order,
                              product_registry: insert.product_registry, quantity: 2)

    rows = described_class.new(run).rows
    insert_row = rows.find { |row| row[:insert_item] }

    expect(insert_row).to include(
      shelf_label: "同梱物", sku: insert.sku, product_name: insert.product_name,
      lot_number: nil, expiry_date: nil, total_quantity: 2, insert_item: true
    )
    expect(insert_row[:slips]).to eq([ { slip_number: "DSP-PICK-INSERT", quantity: 2 } ])
  end
end
