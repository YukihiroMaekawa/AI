# frozen_string_literal: true

require "rails_helper"
require "pdf/reader"
require "stringio"

RSpec.describe Inbound::PurchaseOrderPdf do
  def extract(pdf_binary)
    reader = PDF::Reader.new(StringIO.new(pdf_binary))
    [ reader.page_count, reader.pages.map(&:text).join("\n") ]
  end

  it "prints supplier, lines, tax breakdown and totals" do
    purchase_order = PurchaseOrder.new(
      supplier: suppliers(:sup_one), warehouse: warehouses(:main),
      order_date: Date.new(2026, 12, 11), desired_delivery_date: Date.new(2026, 12, 18)
    )
    purchase_order.build_lines([
      { product_variant_id: product_variants(:one).id, quantity: 2, unit_price: 1000, tax_rate: 10 },
      { product_variant_id: product_variants(:two).id, quantity: 1, unit_price: 500, tax_rate: 8 }
    ])
    purchase_order.save!

    pages, text = extract(described_class.new(purchase_order).render)
    expect(pages).to eq(1)
    expect(text).to include("発注書")
    expect(text).to include("仕入先A 御中")
    expect(text).to include(purchase_order.order_number)
    expect(text).to include("SKU-001 商品A")
    expect(text).to include("税抜小計: 2,500円")
    expect(text).to include("消費税（10%対象 2,000円）: 200円")
    expect(text).to include("消費税（8%対象 500円）: 40円")
    expect(text).to include("合計金額（税込）: 2,740円")
  end

  it "prints without an address line when the supplier has no address" do
    supplier = Supplier.create!(code: "SUP-003", name: "仕入先C")
    purchase_order = PurchaseOrder.new(
      supplier: supplier, warehouse: warehouses(:main),
      order_date: Date.new(2026, 12, 11), desired_delivery_date: Date.new(2026, 12, 18)
    )
    purchase_order.build_lines([
      { product_variant_id: product_variants(:one).id, quantity: 1, unit_price: 1000, tax_rate: 10 }
    ])
    purchase_order.save!

    pages, text = extract(described_class.new(purchase_order).render)
    expect(pages).to eq(1)
    expect(text).to include("仕入先C 御中")
    expect(text).to include("合計金額（税込）: 1,100円")
  end
end
