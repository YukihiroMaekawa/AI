# frozen_string_literal: true

require "rails_helper"

# 箱割りの複合条件（C2相当）: 容積率（未設定／割り切れる／割り切れない／100）
# × 箱の埋まり具合（ちょうど満杯／溢れ）× 配送種別の組み合わせを固定する。
# 基本の検証は box_packer_spec が担う。
RSpec.describe "BoxPacker combinations" do
  def build_product(code:, volume_rate: nil, mail: false, cool: false)
    Product.create!(code: code, name: "商品#{code}", category: "テスト", weight_grams: 100,
                    packing_type: "small", volume_rate: volume_rate,
                    mail_delivery: mail, cool_delivery: cool)
  end

  # lines は [product, quantity, shelf] の配列。棚を指定して引当の並び順を決める
  def build_order(lines, number:)
    order = Order.new(
      order_number: number, recipient_name: "箱割り太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    lines.each do |product, quantity, shelf|
      create_stocked_product(code: product.code, quantity: 100, shelf: shelf, product: product)
      order.order_lines.build(product: product, quantity: quantity)
    end
    order.save!
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  def box_item_quantities(order)
    order.shipment_boxes.ordered.map { |box| box.items.sum(&:quantity) }
  end

  it "unrated products ride along in the first box without consuming capacity" do
    unrated = build_product(code: "BPC-U")
    rated = build_product(code: "BPC-R", volume_rate: 50)
    order = build_order(
      [ [ unrated, 30, shelves(:a001_001) ], [ rated, 3, shelves(:a001_002) ] ],
      number: "ORD-BPC-001"
    )

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 容積率の大きい順に詰めるため、未設定（0）は最後尾。
    # 1箱目: 容積率50を2個（ちょうど100）+ 容積を消費しない30個を同梱。2箱目: 残り1個
    expect(box_item_quantities(order)).to eq([ 32, 1 ])
    first_box_products = boxes[0].items.map { |item| item.allocation.stock.product }.uniq
    expect(first_box_products).to contain_exactly(unrated, rated)
    expect(boxes[1].items.map { |item| item.allocation.stock.product }).to eq([ rated ])
  end

  it "breaks volume-rate ties by location and shelf order" do
    later_shelf = build_product(code: "BPC-L60", volume_rate: 60)
    earlier_shelf = build_product(code: "BPC-E60", volume_rate: 60)
    filler = build_product(code: "BPC-F40", volume_rate: 40)
    order = build_order(
      [ [ later_shelf, 1, shelves(:a001_002) ],
        [ earlier_shelf, 1, shelves(:a001_001) ],
        [ filler, 1, shelves(:a001_002) ] ],
      number: "ORD-BPC-007"
    )

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 同率60同士は棚の若い順が先。1箱目: 若い棚の60 + 40、2箱目: 残りの60
    expect(boxes[0].items.map { |item| item.allocation.stock.product })
      .to contain_exactly(earlier_shelf, filler)
    expect(boxes[1].items.map { |item| item.allocation.stock.product })
      .to eq([ later_shelf ])
  end

  it "slip sequences run across delivery types even when a type overflows" do
    normal = build_product(code: "BPC-N", volume_rate: 20) # 6個で2箱（5+1）
    mail = build_product(code: "BPC-M", mail: true)
    order = build_order(
      [ [ normal, 6, shelves(:a001_001) ], [ mail, 1, shelves(:a001_001) ] ],
      number: "ORD-BPC-002"
    )

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.map(&:delivery_type)).to eq(%w[normal normal mail])
    expect(boxes.map(&:sequence)).to eq([ 1, 2, 3 ])
    expect(boxes.map { |box| box.slip_number[-2, 2] }).to eq(%w[01 02 03])
    expect(box_item_quantities(order)).to eq([ 5, 1, 1 ])
  end

  it "a volume rate that does not divide the capacity floors per box" do
    product = build_product(code: "BPC-30", volume_rate: 30) # 1箱3個（90）まで
    order = build_order([ [ product, 7, shelves(:a001_001) ] ], number: "ORD-BPC-003")

    BoxPacker.new(order).pack!

    expect(box_item_quantities(order)).to eq([ 3, 3, 1 ])
  end

  it "a volume rate of 100 puts exactly one item in each box" do
    product = build_product(code: "BPC-100", volume_rate: 100)
    order = build_order([ [ product, 2, shelves(:a001_001) ] ], number: "ORD-BPC-004")

    BoxPacker.new(order).pack!

    expect(box_item_quantities(order)).to eq([ 1, 1 ])
  end

  it "the next allocation tops up the box when it fits exactly to the capacity" do
    first = build_product(code: "BPC-T1", volume_rate: 30) # 3個で使用量90
    second = build_product(code: "BPC-T2", volume_rate: 10) # 1個でちょうど100になる
    order = build_order(
      [ [ first, 3, shelves(:a001_001) ], [ second, 2, shelves(:a001_002) ] ],
      number: "ORD-BPC-006"
    )

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 1箱目: 30×3 + 10×1 = ちょうど100。2箱目: 残りの10×1
    expect(box_item_quantities(order)).to eq([ 4, 1 ])
    expect(boxes[0].items.map { |item| item.allocation.stock.product }.uniq)
      .to contain_exactly(first, second)
  end

  it "the next allocation starts a new box when the previous one filled it exactly" do
    first = build_product(code: "BPC-A", volume_rate: 50)
    second = build_product(code: "BPC-B", volume_rate: 50)
    order = build_order(
      [ [ first, 2, shelves(:a001_001) ], [ second, 1, shelves(:a001_002) ] ],
      number: "ORD-BPC-005"
    )

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    expect(boxes[0].items.map { |item| item.allocation.stock.product }).to eq([ first ])
    expect(boxes[0].items.sum(&:quantity)).to eq(2)
    expect(boxes[1].items.map { |item| item.allocation.stock.product }).to eq([ second ])
  end
end
