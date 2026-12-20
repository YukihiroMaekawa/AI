# frozen_string_literal: true

require "rails_helper"

# 箱割り: 配送種別ごとに分け、容積率の大きい順に
# 「残り容量に収まる中で一番大きいもの」を詰めていく（best-fit decreasing）
RSpec.describe Shipping::BoxPacker do
  def build_order(lines, number:)
    order = Order.new(
      payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: number, recipient_name: "箱割り太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    lines.each do |product, quantity|
      create_stocked_product(code: product.sku, quantity: 100,
                             shelf: shelves(:a001_001), product: product)
      order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    end
    order.save!
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    order.reload
  end

  it "splits boxes by delivery type with sequential slip numbers" do
    travel_to Time.zone.local(2026, 12, 12, 12, 0, 0) do
      normal = create_product(code: "BP-N")
      mail = create_product(code: "BP-M", mail: true)
      cool = create_product(code: "BP-C", cool: true)
      order = build_order([ [ normal, 2 ], [ mail, 1 ], [ cool, 1 ] ], number: "ORD-BP-001")

      Shipping::BoxPacker.new(order).call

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
    order = build_order([ [ create_product(code: "BP-NO"), 1 ] ], number: "ORD-BP-201")

    expect(order.status).to eq("allocated")
    expect(order.shipment_boxes.count).to eq(0)
  end

  it "volume overflow starts a new box and can split one allocation" do
    product = create_product(code: "BP-V", volume_rate: 20) # 1箱5個まで
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-002")

    Shipping::BoxPacker.new(order).call

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    expect(boxes.map { |box| box.items.sum(&:quantity) }).to eq([ 5, 1 ])
    # 元の引当は1件のまま、箱明細で 5 + 1 に分かれる
    expect(order.allocations.count).to eq(1)
    expect(boxes[1].items.first.allocation).to eq(boxes[0].items.first.allocation)
  end

  it "adds active matching inserts with quantities to only the first box" do
    travel_to Time.zone.local(2026, 12, 20, 12, 0, 0) do
      plan = ProductPlan.create!(code: "INSERT-PLAN", name: "冬企画")
      product = create_product(code: "INSERT-ORDER", volume_rate: 100, product_plan: plan)
      leaflet = create_product(code: "INSERT-LEAFLET", insert_item: true)
      coupon = create_product(code: "INSERT-COUPON", insert_item: true)
      sample = create_product(code: "INSERT-SAMPLE", insert_item: true)
      postcard = create_product(code: "INSERT-POSTCARD", insert_item: true)
      excluded = create_product(code: "INSERT-EXCLUDED", insert_item: true)
      other_product = create_product(code: "INSERT-OTHER")
      order = build_order([ [ product, 2 ] ], number: "ORD-BP-INSERT")
      today = order.created_at.to_date
      add_setting = lambda do |attributes, variant, quantity|
        PackingInsertSetting.create!(
          **attributes,
          items_attributes: [ { product_registry_id: variant.product_registry.id, quantity: quantity } ]
        )
      end

      add_setting.call({ target_type: "all_orders", starts_on: today, ends_on: today }, leaflet, 1)
      add_setting.call({ target_type: "all_orders" }, coupon, 1)
      add_setting.call({ target_type: "product", product: product.product }, sample, 2)
      add_setting.call({ target_type: "product_plan", product_plan: plan }, postcard, 3)
      add_setting.call({ target_type: "customer", customer: order.customer }, sample, 1)
      add_setting.call({ target_type: "all_orders", starts_on: today + 1 }, excluded, 9)
      add_setting.call({ target_type: "product", product: other_product.product }, excluded, 4)
      stock = order.allocations.first.stock
      starting_quantity = stock.quantity

      Shipping::BoxPacker.new(order).call

      boxes = order.shipment_boxes.ordered
      expect(boxes.size).to eq(2)
      expect(boxes.first.inserts.map { |item| [ item.product_registry.product_variant, item.quantity ] })
        .to contain_exactly([ leaflet, 1 ], [ coupon, 1 ], [ sample, 3 ], [ postcard, 3 ])
      expect(boxes.second.inserts).to be_empty
      expect(stock.reload.quantity).to eq(starting_quantity)
      expect(Stock.where(product_variant: [ leaflet, coupon, sample, postcard, excluded ]).count).to eq(0)
    end
  end

  it "keeps products in the same packaging size together and separates other sizes" do
    large_a = create_product(code: "BP-SZ200-A", packaging_size: 200)
    large_b = create_product(code: "BP-SZ200-B", packaging_size: 200)
    medium = create_product(code: "BP-SZ100", packaging_size: 100)
    order = build_order(
      [ [ large_a, 2 ], [ medium, 1 ], [ large_b, 3 ] ],
      number: "ORD-BP-303"
    )

    Shipping::BoxPacker.new(order).call

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    expect(boxes.map do |box|
      box.items.map do |item|
        item.allocation.stock.product_variant.product_registry.packaging_size
      end.uniq
    end).to eq([ [ 200 ], [ 100 ] ])
    expect(boxes.first.items.map { |item| item.allocation.stock.product_variant })
      .to contain_exactly(large_a, large_b)
  end

  it "packs the largest item that fits the remaining capacity (80, 50, 30, 20)" do
    p80 = create_product(code: "BP-80", volume_rate: 80)
    p50 = create_product(code: "BP-50", volume_rate: 50)
    p30 = create_product(code: "BP-30", volume_rate: 30)
    p20 = create_product(code: "BP-20", volume_rate: 20)
    order = build_order([ [ p80, 1 ], [ p50, 1 ], [ p30, 1 ], [ p20, 1 ] ], number: "ORD-BP-301")

    Shipping::BoxPacker.new(order).call

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 1箱目: 80 + 残り容量20に収まる最大の20 = 100。2箱目: 50 + 30 = 80
    expect(boxes[0].items.map { |item| item.allocation.stock.product_variant })
      .to contain_exactly(p80, p20)
    expect(boxes[1].items.map { |item| item.allocation.stock.product_variant })
      .to contain_exactly(p50, p30)
  end

  it "packs 60, 60, 40, 40 into two full boxes, splitting allocations" do
    p60 = create_product(code: "BP-60", volume_rate: 60)
    p40 = create_product(code: "BP-40", volume_rate: 40)
    order = build_order([ [ p60, 2 ], [ p40, 2 ] ], number: "ORD-BP-302")

    Shipping::BoxPacker.new(order).call

    boxes = order.shipment_boxes.ordered
    expect(boxes.size).to eq(2)
    # 各箱 60 + 40 = 100。数量2の引当はどちらも1個ずつ2箱に分かれる
    boxes.each do |box|
      quantities = box.items.to_h { |item| [ item.allocation.stock.product_variant, item.quantity ] }
      expect(quantities).to eq(p60 => 1, p40 => 1)
    end
  end

  it "products without a volume rate ride along in the same box" do
    rated = create_product(code: "BP-R", volume_rate: 50)
    unrated = create_product(code: "BP-U")
    order = build_order([ [ rated, 2 ], [ unrated, 30 ] ], number: "ORD-BP-003")

    Shipping::BoxPacker.new(order).call

    expect(order.shipment_boxes.count).to eq(1)
    expect(order.shipment_boxes.first.items.sum(&:quantity)).to eq(32)
  end

  it "packing requires an allocated order" do
    order = build_order([ [ create_product(code: "BP-X"), 1 ] ], number: "ORD-BP-004")
    Shipping::BoxPacker.new(order).call
    expect {
      Shipping::BoxPacker.new(order.reload).call
    }.to raise_error(Shipping::BoxPacker::InvalidStatus)
  end

  it "unpack requires a packed order" do
    order = build_order([ [ create_product(code: "BP-NP"), 1 ] ], number: "ORD-BP-007")
    expect(order.status).to eq("allocated")

    expect {
      Shipping::BoxUnpacker.new(order).call
    }.to raise_error(Shipping::BoxPacker::InvalidStatus)
    expect(order.reload.status).to eq("allocated")
  end

  it "unpack is rejected when any box has already shipped" do
    product = create_product(code: "BP-AS", volume_rate: 20) # 6個で2箱になる
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-008")
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current)
    Shipping::BoxShipper.new(order.shipment_boxes.ordered.first).call
    expect(order.reload.status).to eq("partially_shipped")

    expect {
      Shipping::BoxUnpacker.new(order.reload).call
    }.to raise_error(Shipping::BoxPacker::AlreadyShipped)
    expect(order.reload.status).to eq("partially_shipped")
    expect(order.shipment_boxes.count).to eq(2)
  end

  it "unpack returns the order to allocated and removes boxes" do
    order = build_order([ [ create_product(code: "BP-Y"), 1 ] ], number: "ORD-BP-005")
    Shipping::BoxPacker.new(order).call
    Shipping::BoxUnpacker.new(order.reload).call
    expect(order.reload.status).to eq("allocated")
    expect(order.shipment_boxes.count).to eq(0)
  end

  it "individual packing creates one packing run shared by all boxes" do
    normal = create_product(code: "BP-PN")
    mail = create_product(code: "BP-PM", mail: true)
    order = build_order([ [ normal, 2 ], [ mail, 1 ] ], number: "ORD-BP-101")

    expect {
      Shipping::BoxPacker.new(order).call
    }.to change { PackingRun.count }.by(1)

    runs = order.shipment_boxes.map(&:packing_run).uniq
    expect(runs.size).to eq(1)
    expect(runs.first.boxes_count).to eq(2)
    expect(runs.first.orders_count).to eq(1)
    expect(runs.first.exported?).to be_falsey
  end

  it "unpack deletes the packing run when no boxes remain" do
    order = build_order([ [ create_product(code: "BP-PR"), 1 ] ], number: "ORD-BP-102")
    Shipping::BoxPacker.new(order).call
    run = order.shipment_boxes.first.packing_run

    expect {
      Shipping::BoxUnpacker.new(order.reload).call
    }.to change { PackingRun.count }.by(-1)
    expect(PackingRun.find_by(id: run.id)).to be_nil
  end

  it "orders packed with the same run keep the run when one order is unpacked" do
    run = PackingRun.create!
    order_a = build_order([ [ create_product(code: "BP-SA"), 1 ] ], number: "ORD-BP-103")
    order_b = build_order([ [ create_product(code: "BP-SB"), 1 ] ], number: "ORD-BP-104")
    Shipping::BoxPacker.new(order_a).call(packing_run: run)
    Shipping::BoxPacker.new(order_b).call(packing_run: run)
    expect(run.reload.orders_count).to eq(2)

    Shipping::BoxUnpacker.new(order_a.reload).call

    expect(PackingRun.exists?(run.id)).to be_truthy
    expect(run.reload.boxes_count).to eq(1)
    expect(run.orders_count).to eq(1)
  end

  it "unpack is allowed even after the slips were exported" do
    order = build_order([ [ create_product(code: "BP-EX"), 1 ] ], number: "ORD-BP-105")
    Shipping::BoxPacker.new(order).call
    order.shipment_boxes.first.packing_run.update!(exported_at: Time.current)

    Shipping::BoxUnpacker.new(order.reload).call
    expect(order.reload.status).to eq("allocated")
  end

  it "shipping one box makes the order partially_shipped until every box is shipped" do
    product = create_product(code: "BP-S", volume_rate: 20)
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-006")
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current)

    first, second = order.shipment_boxes.ordered
    Shipping::BoxShipper.new(first).call
    expect(order.reload.status).to eq("partially_shipped")
    Shipping::BoxShipper.new(second).call
    expect(order.reload.status).to eq("shipped")
    stock = Stock.find_by(product_variant: product)
    expect(stock.quantity).to eq(94)
    expect(stock.allocated_quantity).to eq(0)
  end
end
