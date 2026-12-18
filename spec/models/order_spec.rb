# frozen_string_literal: true

require "rails_helper"

RSpec.describe Order do
  def build_order(number: "ORD-MDL-100")
    order = Order.new(
      payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: number, recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    order.order_lines.build(product_variant: product_variants(:one), quantity: 1)
    order.save!
    order
  end

  def allocated_order(number: "ORD-MDL-101")
    create_allocated_order(
      order_number: number, product: products(:one), quantity: 5,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "status must be one of the defined enum values" do
    order = build_order

    Order::STATUSES.each_key do |status|
      order.status = status
      expect(order.valid?).to be_truthy, "status=#{status} は有効なはず"
    end

    order.status = "bogus"
    expect(order.valid?).to be_falsey
    expect(order.errors[:status]).to be_present
  end

  it "payment_method is required and must be one of the defined values" do
    order = build_order
    expect(order.payment_method).to eq("credit_card")
    expect(order.payment_method_label).to eq("クレジットカード")

    Order::PAYMENT_METHODS.each do |value, label|
      order.payment_method = value
      expect(order.valid?).to be_truthy, "payment_method=#{value} は有効なはず"
      expect(order.payment_method_label).to eq(label)
    end

    order.payment_method = ""
    expect(order.valid?).to be_falsey
    expect(order.errors[:payment_method]).to be_present

    order.payment_method = nil
    expect(order.valid?).to be_falsey
    expect(order.errors[:payment_method]).to be_present

    order.payment_method = "bitcoin"
    expect(order.valid?).to be_falsey
    expect(order.errors[:payment_method]).to be_present
  end

  it "an allocated order cannot change its header or lines" do
    order = allocated_order
    expect(order.status).to eq("allocated")

    expect(order.update(recipient_name: "変更後")).to be_falsey
    expect(order.errors[:base]).to be_present

    order.order_lines.build(product_variant: product_variants(:two), quantity: 1)
    expect(order.save).to be_falsey
    expect(order.errors[:base]).to be_present
  end

  it "a packed order cannot change its contents either" do
    order = allocated_order(number: "ORD-MDL-102")
    expect(order.update(status: "packed")).to be_truthy

    expect(order.update(recipient_address: "変更後の住所")).to be_falsey
    expect(order.errors[:base]).to be_present
  end

  it "an allocated order cannot be edited even when changing status at the same time" do
    order = allocated_order(number: "ORD-MDL-103")
    stock = order.allocations.first.stock
    allocated_before = stock.allocated_quantity

    expect {
      order.update_with_lines({ status: "pending", recipient_name: "変更後" },
                              [ { product_variant_id: product_variants(:one).id, quantity: 5 } ])
    }.to raise_error(ActiveRecord::RecordInvalid)

    order.reload
    expect(order.status).to eq("allocated")
    expect(order.recipient_name).to eq("テスト")
    expect(order.allocations.count).to eq(1)
    expect(stock.reload.allocated_quantity).to eq(allocated_before)
  end

  it "a packed order keeps its boxes when an edit is attempted" do
    order = create_packed_order(order_number: "ORD-MDL-104", product: products(:one), quantity: 2)
    box_item_ids = order.shipment_box_items.pluck(:id)
    expect(box_item_ids).not_to be_empty

    expect {
      order.update_with_lines({ recipient_address: "変更後の住所" },
                              [ { product_variant_id: product_variants(:one).id, quantity: 2 } ])
    }.to raise_error(ActiveRecord::RecordInvalid)

    expect(order.reload.shipment_box_items.pluck(:id)).to eq(box_item_ids)
    expect(order.recipient_address).to eq("東京都千代田区1-1-1")
  end

  it "shipped, returned and cancelled orders cannot be edited" do
    %w[shipped partially_returned fully_returned cancelled].each_with_index do |status, i|
      order = build_order(number: "ORD-MDL-11#{i}")
      order.update!(status: status)

      expect {
        order.update_with_lines({ recipient_name: "変更後" },
                                [ { product_variant_id: product_variants(:one).id, quantity: 1 } ])
      }.to raise_error(ActiveRecord::RecordInvalid)
      expect(order.reload.recipient_name).to eq("テスト")
      expect(order.order_lines.count).to eq(1)
    end
  end

  it "an allocated order cannot be destroyed and keeps its allocated quantity" do
    order = allocated_order(number: "ORD-MDL-105")
    stock = order.allocations.first.stock
    allocated_before = stock.allocated_quantity

    expect(order.destroy).to be_falsey
    expect(Order.exists?(order.id)).to be(true)
    expect(stock.reload.allocated_quantity).to eq(allocated_before)
  end

  it "editable and deletable follow the pending-only rule" do
    order = build_order(number: "ORD-MDL-106")
    expect(order.editable?).to be(true)
    expect(order.deletable?).to be(true)

    order.update!(status: "allocated")
    expect(order.editable?).to be(false)
    expect(order.deletable?).to be(false)

    order.update!(status: "cancelled")
    expect(order.editable?).to be(false)
    expect(order.deletable?).to be(true)
  end

  it "normalize_lines skips blank rows and merges duplicate products" do
    lines = Order.normalize_lines([
      { product_variant_id: "", quantity: 3 },
      { product_variant_id: 0, quantity: 5 },
      { product_variant_id: product_variants(:one).id, quantity: 2 },
      { product_variant_id: product_variants(:one).id, quantity: 4 },
      { product_variant_id: product_variants(:two).id, quantity: 1 }
    ])

    expect(lines).to eq([ { product_variant_id: product_variants(:one).id, quantity: 6 },
                          { product_variant_id: product_variants(:two).id, quantity: 1 } ])
  end

  it "an allocated order with no content changes is valid" do
    order = allocated_order(number: "ORD-MDL-104")

    expect(order.valid?).to be_truthy
    expect(order.save).to be_truthy
  end

  it "an allocated order can still transition status" do
    order = allocated_order(number: "ORD-MDL-103")

    expect(order.update(status: "packed")).to be_truthy
  end

  it "any_box_shipped_or_returned? reflects the boxes' statuses" do
    order = create_packed_order(order_number: "ORD-MDL-201", product: products(:one), quantity: 5)

    expect(order.any_box_shipped_or_returned?).to be_falsey

    order.shipment_boxes.first.update!(status: "shipped")
    expect(order.any_box_shipped_or_returned?).to be_truthy

    order.shipment_boxes.first.update!(status: "returned")
    expect(order.any_box_shipped_or_returned?).to be_truthy
  end

  it "unpackable? is true only for a packed order with no shipped or returned boxes" do
    order = create_packed_order(order_number: "ORD-MDL-203", product: products(:one), quantity: 5)
    expect(order.unpackable?).to be(true)

    # 関連が読み込み済み（一覧表示）でも同じ判定になる
    order.shipment_boxes.load
    expect(order.unpackable?).to be(true)

    order.shipment_boxes.first.update!(status: "shipped")
    order.shipment_boxes.reset
    expect(order.unpackable?).to be(false)

    # 箱割り済みでなければ、箱の状態によらず取消できない
    order.update!(status: "allocated")
    expect(order.unpackable?).to be(false)
  end

  it "box status checks read the latest DB state even when the association is loaded" do
    order = create_packed_order(order_number: "ORD-MDL-202", product: products(:one), quantity: 5)
    order.shipment_boxes.load # 関連をロード済みにしてメモリ上の状態を古くする

    ShipmentBox.find(order.shipment_boxes.first.id).update!(status: "shipped")

    expect(order.any_box_shipped_or_returned?).to be_truthy
    order.refresh_status_from_boxes!
    expect(order.reload.status).to eq("shipped")
  end

  it "Warehouse.default returns the first warehouse by code" do
    expect(Warehouse.default).to eq(warehouses(:main))
  end

  it "overdue? and days_overdue judge by delivery date and status" do
    today = Date.new(2026, 12, 5)
    pending = orders(:ord_001) # 配送予定日 2026-12-01、未出荷
    expect(pending.overdue?(today)).to be_truthy
    expect(pending.days_overdue(today)).to eq(4)

    # 配送予定日当日はまだ遅延ではない
    expect(pending.overdue?(Date.new(2026, 12, 1))).to be_falsey

    # 出荷済・キャンセルは配送予定日を過ぎても遅延に含めない
    expect(orders(:ord_002).overdue?(today)).to be_falsey # 出荷済（予定日 2026-12-03）
    expect(orders(:ord_003).overdue?(Date.new(2026, 12, 15))).to be_falsey # キャンセル
  end

  it "Order.overdue returns unshipped orders past delivery date, most overdue first" do
    today = Date.new(2026, 12, 5)
    allocated = build_order(number: "ORD-MDL-311")
    allocated.update_columns(delivery_date: Date.new(2026, 11, 30), status: "allocated")
    due_today = build_order(number: "ORD-MDL-312")
    due_today.update_columns(delivery_date: today)
    shipped = build_order(number: "ORD-MDL-313")
    shipped.update_columns(delivery_date: Date.new(2026, 11, 29), status: "shipped")

    # フィクスチャの ord_001（2026-12-01・未出荷）も対象。予定日の古い順に並ぶ
    expect(Order.overdue(today)).to eq([ allocated, orders(:ord_001) ])
  end
end
