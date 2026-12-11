# frozen_string_literal: true

require "rails_helper"

# 商品マスターの取扱フラグ（割れ物・危険物）と箱割りの分離ルール
# （2026-12-11 仕様決定）:
# - 危険物は通常品と同梱せず、危険物同士だけで箱を作る（配送種別とは別の分離軸）
# - 割れ物は同梱ルールに影響せず、伝票表示のみ
# - まとめ出荷でも危険物の分離は維持される
RSpec.describe "product handling flags" do
  def build_product(code:, volume_rate: nil, mail: false, cool: false, fragile: false, hazardous: false)
    product = Product.create!(code: code, name: "商品#{code}", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              volume_rate: volume_rate,
                              mail_delivery: mail, cool_delivery: cool,
                              fragile: fragile, hazardous: hazardous)
    create_stocked_product(code: code, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    product
  end

  def build_order(number:, lines:, **attrs)
    order = Order.new({
      order_number: number, recipient_name: "取扱太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    }.merge(attrs))
    lines.each { |product, quantity| order.order_lines.build(product: product, quantity: quantity) }
    order.save!
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  def box_products(box)
    box.items.map { |item| item.allocation.stock.product }.uniq
  end

  it "handling labels list hazardous first, then fragile" do
    expect(build_product(code: "HF-L1", fragile: true, hazardous: true).handling_labels)
      .to eq(%w[危険物 割れ物])
    expect(build_product(code: "HF-L2", fragile: true).handling_labels).to eq(%w[割れ物])
    expect(build_product(code: "HF-L3").handling_labels).to eq([])
  end

  it "hazardous items are packed separately from normal items, hazardous together" do
    normal = build_product(code: "HF-N1")
    haz_a = build_product(code: "HF-H1", hazardous: true)
    haz_b = build_product(code: "HF-H2", hazardous: true)
    order = build_order(number: "ORD-HF-001",
                        lines: [ [ normal, 1 ], [ haz_a, 1 ], [ haz_b, 2 ] ])

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 枝番は通常品の箱→危険物の箱の順
    expect(box_products(boxes[0])).to eq([ normal ])
    expect(boxes[0].handling_labels).to eq([])
    expect(box_products(boxes[1])).to contain_exactly(haz_a, haz_b)
    expect(boxes[1].handling_labels).to eq(%w[危険物])
    expect(boxes.map(&:delivery_type)).to eq(%w[normal normal])
  end

  it "fragile items are packed together with normal items" do
    normal = build_product(code: "HF-N2")
    fragile = build_product(code: "HF-F1", fragile: true)
    order = build_order(number: "ORD-HF-002", lines: [ [ normal, 1 ], [ fragile, 1 ] ])

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(1)
    expect(box_products(boxes[0])).to contain_exactly(normal, fragile)
    expect(boxes[0].handling_labels).to eq(%w[割れ物])
  end

  it "hazardous separation combines with delivery type separation" do
    normal = build_product(code: "HF-N3")
    normal_haz = build_product(code: "HF-H3", hazardous: true)
    mail = build_product(code: "HF-M1", mail: true)
    mail_haz = build_product(code: "HF-H4", mail: true, hazardous: true)
    cool_haz = build_product(code: "HF-H5", cool: true, hazardous: true)
    order = build_order(number: "ORD-HF-003",
                        lines: [ [ normal, 1 ], [ normal_haz, 1 ], [ mail, 1 ],
                                 [ mail_haz, 1 ], [ cool_haz, 1 ] ])

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    # 枝番順: 通常→通常(危険物)→メール便→メール便(危険物)→クール便(危険物)
    expect(boxes.map(&:delivery_type)).to eq(%w[normal normal mail mail cool])
    expect(boxes.map { |box| box_products(box) })
      .to eq([ [ normal ], [ normal_haz ], [ mail ], [ mail_haz ], [ cool_haz ] ])
    expect(boxes.map(&:sequence)).to eq([ 1, 2, 3, 4, 5 ])
  end

  it "hazardous overflow splits into multiple hazardous-only boxes" do
    haz = build_product(code: "HF-H6", hazardous: true, volume_rate: 60)
    normal = build_product(code: "HF-N4", volume_rate: 10)
    order = build_order(number: "ORD-HF-004", lines: [ [ haz, 2 ], [ normal, 1 ] ])

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(3)
    expect(box_products(boxes[0])).to eq([ normal ])
    expect(boxes[1..].map { |box| box_products(box) }).to eq([ [ haz ], [ haz ] ])
  end

  it "consolidated shipment keeps hazardous separation across orders" do
    normal = build_product(code: "HF-N5")
    haz = build_product(code: "HF-H7", hazardous: true)
    order_a = build_order(number: "ORD-HF-005", lines: [ [ normal, 1 ], [ haz, 1 ] ])
    order_b = build_order(number: "ORD-HF-006", lines: [ [ normal, 1 ], [ haz, 1 ] ])

    batch = BatchRun.create!(kind: "box_packing", total_count: 2,
                             input: { order_ids: [ order_a.id, order_b.id ] })
    BoxPackingJob.perform_now(batch.id)

    expect(order_a.reload.status).to eq("packed")
    expect(order_b.reload.status).to eq("packed")
    boxes = ShipmentBox.order(:sequence)
    expect(boxes.size).to eq(2)
    # 通常品の箱と危険物の箱のどちらも、両注文の同梱箱になる
    expect(box_products(boxes[0])).to eq([ normal ])
    expect(boxes[0].member_orders).to eq([ order_a, order_b ])
    expect(box_products(boxes[1])).to eq([ haz ])
    expect(boxes[1].member_orders).to eq([ order_a, order_b ])
    expect(boxes[1].handling_labels).to eq(%w[危険物])
  end
end
