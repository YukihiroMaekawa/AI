# frozen_string_literal: true

require "rails_helper"

# 箱割り: 配送種別ごとに分け、容積率の大きい順に
# 「残り容量に収まる中で一番大きいもの」を詰めていく（best-fit decreasing）
RSpec.describe BoxPacker do
  def build_product(code:, volume_rate: nil, mail: false, cool: false)
    Product.create!(code: code, name: "商品#{code}", category: "テスト", weight_grams: 100,
                    packing_type: "small", volume_rate: volume_rate,
                    mail_delivery: mail, cool_delivery: cool)
  end

  def build_order(lines, number:)
    order = Order.new(
      order_number: number, recipient_name: "箱割り太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    lines.each do |product, quantity|
      create_stocked_product(code: product.code, quantity: 100,
                             shelf: shelves(:a001_001), product: product)
      order.order_lines.build(product: product, quantity: quantity)
    end
    order.save!
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  it "splits boxes by delivery type with sequential slip numbers" do
    travel_to Time.zone.local(2026, 12, 12, 12, 0, 0) do
      normal = build_product(code: "BP-N")
      mail = build_product(code: "BP-M", mail: true)
      cool = build_product(code: "BP-C", cool: true)
      order = build_order([ [ normal, 2 ], [ mail, 1 ], [ cool, 1 ] ], number: "ORD-BP-001")

      BoxPacker.new(order).pack!

      expect(order.reload.status).to eq("packed")
      boxes = order.shipment_boxes.ordered
      expect(boxes.map(&:delivery_type)).to eq(%w[normal mail cool])
      # 伝票番号は箱割り時に箱ごとに採番する（日付は箱割り日、連番は通常→メール便→クール便）
      base = "DSP-#{Time.zone.today.strftime('%Y%m%d')}-#{format('%06d', order.id % 1_000_000)}"
      expect(boxes[0].slip_number).to eq("#{base}-01")
      expect(boxes[1].slip_number).to eq("#{base}-02")
      expect(boxes[2].slip_number).to eq("#{base}-03")
    end
  end

  it "allocation alone does not assign slip numbers" do
    order = build_order([ [ build_product(code: "BP-NO"), 1 ] ], number: "ORD-BP-201")

    expect(order.status).to eq("allocated")
    expect(order.shipment_boxes.count).to eq(0)
  end

  it "volume overflow starts a new box and can split one allocation" do
    product = build_product(code: "BP-V", volume_rate: 20) # 1箱5個まで
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-002")

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    expect(boxes.map { |box| box.items.sum(&:quantity) }).to eq([ 5, 1 ])
    # 元の引当は1件のまま、箱明細で 5 + 1 に分かれる
    expect(order.allocations.count).to eq(1)
    expect(boxes[1].items.first.allocation).to eq(boxes[0].items.first.allocation)
  end

  it "packs the largest item that fits the remaining capacity (80, 50, 30, 20)" do
    p80 = build_product(code: "BP-80", volume_rate: 80)
    p50 = build_product(code: "BP-50", volume_rate: 50)
    p30 = build_product(code: "BP-30", volume_rate: 30)
    p20 = build_product(code: "BP-20", volume_rate: 20)
    order = build_order([ [ p80, 1 ], [ p50, 1 ], [ p30, 1 ], [ p20, 1 ] ], number: "ORD-BP-301")

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 1箱目: 80 + 残り容量20に収まる最大の20 = 100。2箱目: 50 + 30 = 80
    expect(boxes[0].items.map { |item| item.allocation.stock.product })
      .to contain_exactly(p80, p20)
    expect(boxes[1].items.map { |item| item.allocation.stock.product })
      .to contain_exactly(p50, p30)
  end

  it "packs 60, 60, 40, 40 into two full boxes, splitting allocations" do
    p60 = build_product(code: "BP-60", volume_rate: 60)
    p40 = build_product(code: "BP-40", volume_rate: 40)
    order = build_order([ [ p60, 2 ], [ p40, 2 ] ], number: "ORD-BP-302")

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 各箱 60 + 40 = 100。数量2の引当はどちらも1個ずつ2箱に分かれる
    boxes.each do |box|
      quantities = box.items.to_h { |item| [ item.allocation.stock.product, item.quantity ] }
      expect(quantities).to eq(p60 => 1, p40 => 1)
    end
  end

  it "products without a volume rate ride along in the same box" do
    rated = build_product(code: "BP-R", volume_rate: 50)
    unrated = build_product(code: "BP-U")
    order = build_order([ [ rated, 2 ], [ unrated, 30 ] ], number: "ORD-BP-003")

    BoxPacker.new(order).pack!

    expect(order.shipment_boxes.count).to eq(1)
    expect(order.shipment_boxes.first.items.sum(&:quantity)).to eq(32)
  end

  it "packing requires an allocated order" do
    order = build_order([ [ build_product(code: "BP-X"), 1 ] ], number: "ORD-BP-004")
    BoxPacker.new(order).pack!
    expect {
      BoxPacker.new(order.reload).pack!
    }.to raise_error(BoxPacker::InvalidStatus)
  end

  it "unpack requires a packed order" do
    order = build_order([ [ build_product(code: "BP-NP"), 1 ] ], number: "ORD-BP-007")
    expect(order.status).to eq("allocated")

    expect {
      BoxPacker.new(order).unpack!
    }.to raise_error(BoxPacker::InvalidStatus)
    expect(order.reload.status).to eq("allocated")
  end

  it "unpack is rejected when any box has already shipped" do
    product = build_product(code: "BP-AS", volume_rate: 20) # 6個で2箱になる
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-008")
    BoxPacker.new(order).pack!
    order.allocations.update_all(inspected_at: Time.current)
    BoxShipper.new(order.shipment_boxes.ordered.first).ship!
    expect(order.reload.status).to eq("packed")

    expect {
      BoxPacker.new(order.reload).unpack!
    }.to raise_error(BoxPacker::AlreadyShipped)
    expect(order.reload.status).to eq("packed")
    expect(order.shipment_boxes.count).to eq(2)
  end

  it "unpack returns the order to allocated and removes boxes" do
    order = build_order([ [ build_product(code: "BP-Y"), 1 ] ], number: "ORD-BP-005")
    BoxPacker.new(order).pack!
    BoxPacker.new(order.reload).unpack!
    expect(order.reload.status).to eq("allocated")
    expect(order.shipment_boxes.count).to eq(0)
  end

  it "individual packing creates one packing run shared by all boxes" do
    normal = build_product(code: "BP-PN")
    mail = build_product(code: "BP-PM", mail: true)
    order = build_order([ [ normal, 2 ], [ mail, 1 ] ], number: "ORD-BP-101")

    expect {
      BoxPacker.new(order).pack!
    }.to change { PackingRun.count }.by(1)

    runs = order.shipment_boxes.map(&:packing_run).uniq
    expect(runs.size).to eq(1)
    expect(runs.first.boxes_count).to eq(2)
    expect(runs.first.orders_count).to eq(1)
    expect(runs.first.exported?).to be_falsey
  end

  it "unpack deletes the packing run when no boxes remain" do
    order = build_order([ [ build_product(code: "BP-PR"), 1 ] ], number: "ORD-BP-102")
    BoxPacker.new(order).pack!
    run = order.shipment_boxes.first.packing_run

    expect {
      BoxPacker.new(order.reload).unpack!
    }.to change { PackingRun.count }.by(-1)
    expect(PackingRun.find_by(id: run.id)).to be_nil
  end

  it "orders packed with the same run keep the run when one order is unpacked" do
    run = PackingRun.create!
    order_a = build_order([ [ build_product(code: "BP-SA"), 1 ] ], number: "ORD-BP-103")
    order_b = build_order([ [ build_product(code: "BP-SB"), 1 ] ], number: "ORD-BP-104")
    BoxPacker.new(order_a).pack!(packing_run: run)
    BoxPacker.new(order_b).pack!(packing_run: run)
    expect(run.reload.orders_count).to eq(2)

    BoxPacker.new(order_a.reload).unpack!

    expect(PackingRun.exists?(run.id)).to be_truthy
    expect(run.reload.boxes_count).to eq(1)
    expect(run.orders_count).to eq(1)
  end

  it "unpack is allowed even after the slips were exported" do
    order = build_order([ [ build_product(code: "BP-EX"), 1 ] ], number: "ORD-BP-105")
    BoxPacker.new(order).pack!
    order.shipment_boxes.first.packing_run.update!(exported_at: Time.current)

    BoxPacker.new(order.reload).unpack!
    expect(order.reload.status).to eq("allocated")
  end

  it "shipping one box keeps the order packed until every box is shipped" do
    product = build_product(code: "BP-S", volume_rate: 20)
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-006")
    BoxPacker.new(order).pack!
    order.allocations.update_all(inspected_at: Time.current)

    first, second = order.shipment_boxes.ordered
    BoxShipper.new(first).ship!
    expect(order.reload.status).to eq("packed")
    BoxShipper.new(second).ship!
    expect(order.reload.status).to eq("shipped")
    stock = Stock.find_by(product: product)
    expect(stock.quantity).to eq(94)
    expect(stock.allocated_quantity).to eq(0)
  end
end
