# frozen_string_literal: true

require "rails_helper"

# 同一出荷先のまとめ出荷（2026-12-11 仕様決定）:
# 注文は分けたまま箱だけ共通にし、一括箱割りの中で自動同梱する。
# 同一判定は宛名・住所・配送予定日・配送業者・出荷元倉庫の一致。
# ステータスに触れるため、条件の組み合わせ（C2相当）を意識して検証する。
RSpec.describe "consolidated shipment" do
  def build_product(code:, volume_rate: nil, mail: false, cool: false)
    product = create_product(code: code, volume_rate: volume_rate, mail: mail, cool: cool)
    create_stocked_product(code: code, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    product
  end

  def bulk_pack(orders)
    batch = BatchRun.create!(
      kind: "box_packing", total_count: orders.size,
      input: { order_ids: orders.map(&:id) }
    )
    BoxPackingJob.perform_now(batch.id)
    batch.reload
  end

  def inspect_and_ship(box)
    box.allocations.update_all(inspected_at: Time.current)
    Shipping::BoxShipper.new(ShipmentBox.find(box.id)).call
  end

  context "bulk packing two orders to the same destination" do
    before do
      product = build_product(code: "CS-1")
      @order_a = create_allocated_order_with_lines(order_number: "ORD-CS-001",
                                                   lines: [ [ product, 2 ] ])
      @order_b = create_allocated_order_with_lines(order_number: "ORD-CS-002",
                                                   lines: [ [ product, 3 ] ])
      @batch = bulk_pack([ @order_a, @order_b ])
      @box = ShipmentBox.sole
    end

    it "packs both orders and reports the consolidation" do
      expect(@batch.success_count).to eq(2)
      expect(@batch.details.map { |d| d["reason"] }).to all(include("同梱"))
      expect(@order_a.reload.status).to eq("packed")
      expect(@order_b.reload.status).to eq("packed")
    end

    it "puts both orders into one consolidated box" do
      expect(@box.member_orders).to eq([ @order_a, @order_b ])
      expect(@box.order_numbers).to eq(%w[ORD-CS-001 ORD-CS-002])
      expect(@box.consolidated?).to be_truthy
      expect(@box.total_quantity).to eq(5)
    end

    it "uses the smallest order id as the representative for the slip number" do
      expect(@box.order).to eq(@order_a)
      expect(@box.slip_number).to include(format("%06d", @order_a.id % 1_000_000))
    end

    it "shows the same box from both orders" do
      expect(@order_a.shipment_boxes).to eq([ @box ])
      expect(@order_b.shipment_boxes).to eq([ @box ])
    end

    it "records one box and two orders on the packing run" do
      run = @box.packing_run
      expect(run.boxes_count).to eq(1)
      expect(run.orders_count).to eq(2)
    end
  end

  it "carrier blank and explicit default carrier are treated as the same destination" do
    product = build_product(code: "CS-2")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-011", lines: [ [ product, 1 ] ], carrier: nil)
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-012", lines: [ [ product, 1 ] ], carrier: "yamato")

    bulk_pack([ order_a, order_b ])

    expect(ShipmentBox.count).to eq(1)
    expect(ShipmentBox.first.consolidated?).to be_truthy
  end

  # 同一判定の条件が1つでも違えば別箱になる（C2: 各条件の不一致）
  {
    "recipient_name" => { recipient_name: "別人" },
    "recipient_address" => { recipient_address: "大阪府大阪市2-2-2" },
    "delivery_date" => { delivery_date: Date.new(2026, 12, 21) },
    "carrier" => { carrier: "sagawa" }
  }.each do |field, diff|
    it "does not consolidate when #{field} differs" do
      product = build_product(code: "CS-D-#{field}")
      order_a = create_allocated_order_with_lines(order_number: "ORD-CS-D1-#{field}", lines: [ [ product, 1 ] ])
      order_b = create_allocated_order_with_lines(order_number: "ORD-CS-D2-#{field}", lines: [ [ product, 1 ] ], **diff)

      bulk_pack([ order_a, order_b ])

      expect(ShipmentBox.count).to eq(2)
      expect(ShipmentBox.all.map(&:consolidated?)).to all(be_falsey)
    end
  end

  it "does not consolidate orders allocated from different warehouses" do
    product = build_product(code: "CS-WH")
    sub_location = Location.create!(warehouse: warehouses(:sub), code: "S001", name: "サブロケ")
    sub_shelf = Shelf.create!(location: sub_location, code: "001", name: "サブ棚")
    create_stocked_product(code: product.sku, quantity: 100, shelf: sub_shelf, product: product)

    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-021", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-022", lines: [ [ product, 1 ] ],
                          warehouse: warehouses(:sub))

    bulk_pack([ order_a, order_b ])

    expect(ShipmentBox.count).to eq(2)
    expect(ShipmentBox.all.map(&:consolidated?)).to all(be_falsey)
  end

  it "keeps delivery types in separate boxes while consolidating within each type" do
    normal = build_product(code: "CS-N")
    mail = build_product(code: "CS-M", mail: true)
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-031", lines: [ [ normal, 1 ], [ mail, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-032", lines: [ [ normal, 1 ] ])

    bulk_pack([ order_a, order_b ])

    boxes = ShipmentBox.order(:sequence)
    expect(boxes.map(&:delivery_type)).to eq(%w[normal mail])
    expect(boxes[0].member_orders).to eq([ order_a, order_b ])
    expect(boxes[1].member_orders).to eq([ order_a ])
  end

  it "individual packing does not pull in another order to the same destination" do
    product = build_product(code: "CS-I")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-041", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-042", lines: [ [ product, 1 ] ])

    Shipping::BoxPacker.new(order_a).call

    expect(order_a.reload.status).to eq("packed")
    expect(order_b.reload.status).to eq("allocated")
    expect(ShipmentBox.count).to eq(1)
    expect(ShipmentBox.first.member_orders).to eq([ order_a ])

    Shipping::BoxPacker.new(order_b.reload).call
    expect(ShipmentBox.count).to eq(2)
    expect(ShipmentBox.all.map(&:consolidated?)).to all(be_falsey)
  end

  it "bulk packing only consolidates the selected orders, leaving unselected ones alone" do
    product = build_product(code: "CS-P")
    orders = (1..3).map do |i|
      create_allocated_order_with_lines(order_number: "ORD-CS-05#{i}", lines: [ [ product, 1 ] ])
    end

    bulk_pack(orders.first(2))

    expect(ShipmentBox.count).to eq(1)
    expect(ShipmentBox.first.member_orders).to eq(orders.first(2))
    expect(orders[2].reload.status).to eq("allocated")
    expect(orders[2].shipment_boxes).to be_empty
  end

  it "capacity overflow splits into multiple boxes and keeps consolidation" do
    product = build_product(code: "CS-V", volume_rate: 30) # 1箱3個まで
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-061", lines: [ [ product, 2 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-062", lines: [ [ product, 2 ] ])

    bulk_pack([ order_a, order_b ])

    boxes = ShipmentBox.order(:sequence)
    expect(boxes.size).to eq(2)
    expect(boxes.map(&:total_quantity)).to eq([ 3, 1 ])
    # 1箱目には両注文の商品が入る
    expect(boxes[0].member_orders).to eq([ order_a, order_b ])
    expect(order_a.shipment_boxes.count).to eq(1)
    expect(order_b.shipment_boxes.count).to eq(2)
  end

  it "shipping a consolidated box ships both orders and decrements stock once per item" do
    product = build_product(code: "CS-S")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-071", lines: [ [ product, 2 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-072", lines: [ [ product, 3 ] ])
    bulk_pack([ order_a, order_b ])
    box = ShipmentBox.first

    inspect_and_ship(box)

    expect(box.reload.status).to eq("shipped")
    expect(order_a.reload.status).to eq("shipped")
    expect(order_b.reload.status).to eq("shipped")
    stock = Stock.find_by!(product_variant: product)
    expect(stock.quantity).to eq(95)
    expect(stock.allocated_quantity).to eq(0)
  end

  it "returning a consolidated box reflects on both orders, and cancelling restores both" do
    product = build_product(code: "CS-R")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-081", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-082", lines: [ [ product, 1 ] ])
    bulk_pack([ order_a, order_b ])
    box = ShipmentBox.first
    inspect_and_ship(box)

    record = ShipmentReturn.create!(shipment_box: ShipmentBox.find(box.id),
                                    return_reason: return_reasons(:defective))
    expect(order_a.reload.status).to eq("fully_returned")
    expect(order_b.reload.status).to eq("fully_returned")

    record.destroy!
    expect(order_a.reload.status).to eq("shipped")
    expect(order_b.reload.status).to eq("shipped")
  end

  it "return status is derived per order from the boxes containing its items" do
    product = build_product(code: "CS-R2", volume_rate: 30) # 1箱3個まで
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-091", lines: [ [ product, 2 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-092", lines: [ [ product, 2 ] ])
    bulk_pack([ order_a, order_b ])
    first, second = ShipmentBox.order(:sequence)
    # 1箱目: A2個+B1個、2箱目: B1個
    inspect_and_ship(first)
    expect(order_a.reload.status).to eq("shipped")
    # B は未出庫の箱が残るので一部出荷済み
    expect(order_b.reload.status).to eq("partially_shipped")
    inspect_and_ship(second)
    expect(order_b.reload.status).to eq("shipped")

    ShipmentReturn.create!(shipment_box: ShipmentBox.find(first.id),
                           return_reason: return_reasons(:defective))
    # A は全量が返品箱に入っていたので全返品、B は一部だけなので一部返品
    expect(order_a.reload.status).to eq("fully_returned")
    expect(order_b.reload.status).to eq("partially_returned")
  end

  it "unpacking from a non-representative order returns all consolidated orders to allocated" do
    product = build_product(code: "CS-U")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-101", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-102", lines: [ [ product, 1 ] ])
    bulk_pack([ order_a, order_b ])
    run = ShipmentBox.first.packing_run

    unpacked = Shipping::BoxUnpacker.new(order_b.reload).call

    expect(unpacked).to eq([ order_a, order_b ])
    expect(order_a.reload.status).to eq("allocated")
    expect(order_b.reload.status).to eq("allocated")
    expect(ShipmentBox.count).to eq(0)
    expect(PackingRun.find_by(id: run.id)).to be_nil
  end

  it "unpacking consolidated boxes is rejected when one of them has shipped" do
    product = build_product(code: "CS-U2", volume_rate: 30) # 1箱3個までで2箱になる
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-111", lines: [ [ product, 2 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-112", lines: [ [ product, 2 ] ])
    bulk_pack([ order_a, order_b ])
    inspect_and_ship(ShipmentBox.order(:sequence).first)

    expect {
      Shipping::BoxUnpacker.new(order_b.reload).call
    }.to raise_error(Shipping::BoxPacker::AlreadyShipped)
    expect(order_a.reload.status).to eq("shipped")
    expect(order_b.reload.status).to eq("partially_shipped")
    expect(ShipmentBox.count).to eq(2)
  end

  it "inspection accepts slip QRs of every consolidated order and rejects other orders" do
    product = build_product(code: "CS-Q")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-121", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-122", lines: [ [ product, 1 ] ])
    other = create_allocated_order_with_lines(order_number: "ORD-CS-123", lines: [ [ product, 1 ] ],
                        recipient_name: "別人")
    bulk_pack([ order_a, order_b ])
    box = ShipmentBox.first
    shelf_code = shelves(:a001_001).qr_payload

    # 代表注文でない同梱注文の伝票QRも検品できる
    result = Shipping::InspectionVerifier::Verify.new(box).call(order_b.allocations.first.qr_payload, shelf_code)
    expect(result[:result]).to eq("ok")

    result = Shipping::InspectionVerifier::Verify.new(box).call(other.allocations.first.qr_payload, shelf_code)
    expect(result[:result]).to eq("ng")
    expect(result[:message]).to include("別の注文")
  end

  it "an order with a consolidated box cannot be destroyed until unpacked and released" do
    product = build_product(code: "CS-DEL")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-141", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-142", lines: [ [ product, 1 ] ])
    bulk_pack([ order_a, order_b ])

    expect(order_b.reload.destroy).to be_falsey
    expect(order_b.errors[:base].first).to include("箱割り済みの注文は削除できません")
    expect(ShipmentBox.count).to eq(1)

    Shipping::BoxUnpacker.new(order_b.reload).call
    # 箱割り取消後は引当済みのため、引当も取り消して未出荷に戻すまで削除できない
    expect(order_b.reload.destroy).to be_falsey
    Orders::OrderAllocator::Release.new(order_b.reload).call
    expect(order_b.reload.destroy).to be_truthy
  end

  it "picking list aggregates a consolidated run by shelf and product" do
    product = build_product(code: "CS-PICK")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-151", lines: [ [ product, 2 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-152", lines: [ [ product, 3 ] ])
    bulk_pack([ order_a, order_b ])
    run = ShipmentBox.first.packing_run

    rows = Shipping::PickingListBuilder.new(run).rows

    expect(rows.size).to eq(1)
    expect(rows.first[:total_quantity]).to eq(5)
    expect(rows.first[:slips]).to eq(
      [ { slip_number: ShipmentBox.first.slip_number, quantity: 5 } ]
    )
    expect(run.orders_count).to eq(2)
  end

  it "fires packing.completed for each consolidated order with all order numbers in the payload" do
    create_webhook(%w[packing.completed])
    product = build_product(code: "CS-W")
    order_a = create_allocated_order_with_lines(order_number: "ORD-CS-131", lines: [ [ product, 1 ] ])
    order_b = create_allocated_order_with_lines(order_number: "ORD-CS-132", lines: [ [ product, 1 ] ])

    expect {
      bulk_pack([ order_a, order_b ])
    }.to change { WebhookDelivery.where(event: "packing.completed").count }.by(2)

    payload = WebhookDelivery.where(event: "packing.completed").last.payload
    box_payload = payload.dig("data", "boxes").first
    expect(box_payload["order_number"]).to eq("ORD-CS-131")
    expect(box_payload["order_numbers"]).to eq(%w[ORD-CS-131 ORD-CS-132])
    expect(box_payload["items"].map { |item| item["order_number"] })
      .to contain_exactly("ORD-CS-131", "ORD-CS-132")
  end
end
