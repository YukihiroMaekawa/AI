# frozen_string_literal: true

require "rails_helper"
require "pdf/reader"
require "stringio"

# 配送伝票PDF: 埋め込みフォント（IPAexゴシック）でも pdf-reader で
# テキスト抽出できるため、印字内容そのものを検証する。
RSpec.describe Shipping::DeliverySlipPdf do
  def build_packed_order(number:, quantity: 2, volume_rate: nil)
    product = create_product(code: "SLIP-P", name: "伝票テスト商品", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              volume_rate: volume_rate)
    create_stocked_product(code: product.sku, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    order = create_order_with_line(
      order_number: number, product: product, quantity: quantity,
      recipient_name: "伝票花子", recipient_address: "大阪府大阪市2-2-2",
      recipient_phone: "06-0000-0000"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload
  end

  def extract(pdf_binary)
    reader = PDF::Reader.new(StringIO.new(pdf_binary))
    [ reader.pages.size, reader.pages.map(&:text).join("\n") ]
  end

  context "a slip for one packed order" do
    before do
      order = build_packed_order(number: "ORD-SLIP-001")
      @box = order.shipment_boxes.first
      @pages, @text = extract(Shipping::DeliverySlipPdf.new(@box).render)
    end

    it "renders one page with the slip and order numbers" do
      expect(@pages).to eq(1)
      expect(@text).to include("配送伝票")
      expect(@text).to include("伝票番号: #{@box.slip_number}")
      expect(@text).to include("注文番号: ORD-SLIP-001")
    end

    it "shows the delivery type and carrier" do
      expect(@text).to include("配送種別: 通常")
      expect(@text).to include("配送業者: ヤマト運輸")
    end

    it "shows the recipient name, address and phone" do
      expect(@text).to include("伝票花子")
      expect(@text).to include("大阪府大阪市2-2-2")
      expect(@text).to include("電話: 06-0000-0000")
    end

    it "shows the item and quantity" do
      expect(@text).to include("SLIP-P 伝票テスト商品")
      expect(@text).to include("数量: 2")
    end
  end

  it "render_boxes emits one page per box with each slip number" do
    order = build_packed_order(number: "ORD-SLIP-002", quantity: 6, volume_rate: 20)
    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)

    pages, text = extract(Shipping::DeliverySlipPdf.render_boxes(boxes))

    expect(pages).to eq(2)
    boxes.each { |box| expect(text).to include("伝票番号: #{box.slip_number}") }
  end
  it "slip shows handling warnings for hazardous and fragile items" do
    haz = create_product(code: "SLIP-HAZ", name: "危険物商品", category: "テスト",
                          weight_grams: 100, packing_type: "small", hazardous: true)
    fra = create_product(code: "SLIP-FRA", name: "割れ物商品", category: "テスト",
                          weight_grams: 100, packing_type: "small", fragile: true)
    [ haz, fra ].each do |product|
      create_stocked_product(code: product.sku, quantity: 100,
                             shelf: shelves(:a001_001), product: product)
    end
    order = Order.new(payment_method: "credit_card", order_number: "ORD-SLIP-003", customer: customers(:cus_one), recipient_name: "伝票花子",
                      recipient_address: "大阪府大阪市2-2-2",
                      delivery_date: Date.new(2026, 12, 20), status: "pending")
    order.order_lines.build(product_variant: haz, quantity: 1)
    order.order_lines.build(product_variant: fra, quantity: 1)
    order.save!
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call

    boxes = order.reload.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    _pages, normal_text = extract(Shipping::DeliverySlipPdf.new(boxes[0]).render)
    expect(normal_text).to include("取扱注意: 割れ物")
    expect(normal_text).to include("SLIP-FRA 割れ物商品【割れ物】")

    _pages, haz_text = extract(Shipping::DeliverySlipPdf.new(boxes[1]).render)
    expect(haz_text).to include("取扱注意: 危険物")
    expect(haz_text).to include("SLIP-HAZ 危険物商品【危険物】")
  end
end
