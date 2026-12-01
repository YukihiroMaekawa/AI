# frozen_string_literal: true

require "rails_helper"
require "pdf/reader"
require "stringio"

# 配送伝票PDF: 埋め込みフォント（IPAexゴシック）でも pdf-reader で
# テキスト抽出できるため、印字内容そのものを検証する。
RSpec.describe DeliverySlipPdf do
  def build_packed_order(number:, quantity: 2, volume_rate: nil)
    product = Product.create!(code: "SLIP-P", name: "伝票テスト商品", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              volume_rate: volume_rate)
    create_stocked_product(code: product.code, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    order = create_order_with_line(
      order_number: number, product: product, quantity: quantity,
      recipient_name: "伝票花子", recipient_address: "大阪府大阪市2-2-2",
      recipient_phone: "06-0000-0000"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.reload
  end

  def extract(pdf_binary)
    reader = PDF::Reader.new(StringIO.new(pdf_binary))
    [ reader.pages.size, reader.pages.map(&:text).join("\n") ]
  end

  it "slip contains slip number, order number, recipient and item details" do
    order = build_packed_order(number: "ORD-SLIP-001")
    box = order.shipment_boxes.first

    pages, text = extract(DeliverySlipPdf.new(box).render)

    expect(pages).to eq(1)
    expect(text).to include("配送伝票")
    expect(text).to include("伝票番号: #{box.slip_number}")
    expect(text).to include("注文番号: ORD-SLIP-001")
    expect(text).to include("配送種別: 通常")
    expect(text).to include("配送業者: ヤマト運輸")
    expect(text).to include("伝票花子")
    expect(text).to include("大阪府大阪市2-2-2")
    expect(text).to include("電話: 06-0000-0000")
    expect(text).to include("SLIP-P 伝票テスト商品")
    expect(text).to include("数量: 2")
  end

  it "render_boxes emits one page per box with each slip number" do
    order = build_packed_order(number: "ORD-SLIP-002", quantity: 6, volume_rate: 20)
    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)

    pages, text = extract(DeliverySlipPdf.render_boxes(boxes))

    expect(pages).to eq(2)
    boxes.each { |box| expect(text).to include("伝票番号: #{box.slip_number}") }
  end
end
