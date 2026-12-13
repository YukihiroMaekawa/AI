# frozen_string_literal: true

require "rails_helper"
require "pdf/reader"
require "stringio"

# ピッキングリストPDF: 配送伝票PDFと同じく pdf-reader で印字内容を検証する
RSpec.describe Shipping::PickingListPdf do
  def packed_run
    order = create_order_with_line(
      order_number: "ORD-PICK-PDF", product: products(:one), quantity: 2,
      recipient_name: "ピック太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload.shipment_boxes.first.packing_run
  end

  def extract(pdf_binary)
    reader = PDF::Reader.new(StringIO.new(pdf_binary))
    [ reader.pages.size, reader.pages.map(&:text).join("\n") ]
  end

  it "contains the packing run number, shelf, product, lot and slip breakdown" do
    run = packed_run
    rows = Shipping::PickingListBuilder.new(run).rows

    pages, text = extract(described_class.new(run, rows).render)

    expect(pages).to eq(1)
    expect(text).to include("ピッキングリスト")
    expect(text).to include("箱割り番号: #{run.id}")
    expect(text).to include(products(:one).code)
    expect(text).to include(rows.first[:lot_number])
    expect(text).to include("合計数量: 2")
    expect(text).to include(run.shipment_boxes.first.slip_number)
  end

  it "renders many rows across multiple pages without error" do
    run = PackingRun.create!
    rows = Array.new(40) do |i|
      {
        location_code: "A001", shelf_code: format("%03d", i + 1),
        shelf_label: "A001 第1倉庫 / 棚#{format('%03d', i + 1)}",
        product_code: "SKU-001", product_name: "商品A",
        lot_number: format("LOT-20261211-%06d", i + 1), expiry_date: nil,
        total_quantity: 1,
        slips: [ { slip_number: format("DSP-20261211-%06d-01", i + 1), quantity: 1 } ]
      }
    end

    pages, text = extract(described_class.new(run, rows).render)

    expect(pages).to be > 1
    expect(text).to include("賞味期限: なし")
  end
end
