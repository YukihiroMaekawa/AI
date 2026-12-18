# frozen_string_literal: true

require "rails_helper"

# 返品の在庫戻し: 箱の全量を元の棚・ロットへ戻す。
# 在庫を触る処理のため、条件の組み合わせは
# return_restocker_combinations_spec でも固定する（C2）。
RSpec.describe Shipping::ReturnRestocker do
  # 注文を作成→引当→箱割り→検品→出庫→返品登録まで進め、
  # [注文, 箱, 返品レコード] を返す。lines は [商品, 数量] の配列。
  # 箱が複数になる場合は先頭の箱だけを出庫・返品する
  def ship_and_return(order_number:, lines:)
    order = Order.new(
      payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: order_number,
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20),
      status: "pending"
    )
    lines.each { |product, quantity| order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity) }
    order.save!
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    [ order.reload, box.reload, record ]
  end

  it "restocks the full box quantity to the original shelves and lots" do
    # 商品A 25個は棚a001_001（在庫10）と棚a001_002（在庫20）に分かれて引当される。
    # 商品B 2個は棚a002_001（在庫5）から引当される
    _order, _box, record = ship_and_return(
      order_number: "ORD-RST-001",
      lines: [ [ products(:one), 25 ], [ products(:two), 2 ] ]
    )
    expect(stocks(:a_001).reload.quantity).to eq(0)
    expect(stocks(:a_002).reload.quantity).to eq(5)
    expect(stocks(:b_001).reload.quantity).to eq(3)

    Shipping::ReturnRestocker.new(record).call

    expect(stocks(:a_001).reload.quantity).to eq(10)
    expect(stocks(:a_002).reload.quantity).to eq(20)
    expect(stocks(:b_001).reload.quantity).to eq(5)
    expect(record.reload.restocked_at).to be_present
    expect(record.restocked?).to be(true)
  end

  it "syncs the product stock aggregate and leaves allocated quantities untouched" do
    _order, _box, record = ship_and_return(
      order_number: "ORD-RST-002",
      lines: [ [ products(:one), 25 ] ]
    )
    aggregate = ProductVariantStock.find_by!(product_variant: product_variants(:one), warehouse: warehouses(:main))
    expect(aggregate.quantity).to eq(5)
    # 別の注文の引当が残っている状態を再現する
    stocks(:a_002).update!(allocated_quantity: 4)

    Shipping::ReturnRestocker.new(record).call

    expect(aggregate.reload.quantity).to eq(30)
    expect(aggregate.allocated_quantity).to eq(4)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(0)
    expect(stocks(:a_002).reload.allocated_quantity).to eq(4)
  end

  it "restocks only the returned box when one allocation is split across boxes" do
    data = create_stocked_product(code: "SKU-RST-SPLIT", quantity: 2,
                                  shelf: shelves(:a002_001), volume_rate: 60)
    order = Order.new(
      payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: "ORD-RST-003",
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20),
      status: "pending"
    )
    order.order_lines.build(product_variant: data[:product], quantity: 2)
    order.save!
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current)
    expect(order.shipment_boxes.count).to eq(2)
    order.shipment_boxes.each { |box| Shipping::BoxShipper.new(box).call }
    expect(data[:stock].reload.quantity).to eq(0)

    record = ShipmentReturn.create!(shipment_box: order.shipment_boxes.first,
                                    return_reason: return_reasons(:defective))
    Shipping::ReturnRestocker.new(record).call

    # 返品した箱の1個だけが戻り、もう1箱分は戻らない
    expect(data[:stock].reload.quantity).to eq(1)
  end

  it "rejects a second restock and changes nothing" do
    _order, _box, record = ship_and_return(
      order_number: "ORD-RST-004",
      lines: [ [ products(:one), 5 ] ]
    )
    Shipping::ReturnRestocker.new(record).call
    restocked_at = record.reload.restocked_at
    quantity = stocks(:a_001).reload.quantity

    expect {
      Shipping::ReturnRestocker.new(record).call
    }.to raise_error(Shipping::ReturnRestocker::AlreadyRestocked, /在庫戻し済み/)
    expect(stocks(:a_001).reload.quantity).to eq(quantity)
    expect(record.reload.restocked_at).to eq(restocked_at)
  end

  it "blocks cancelling the return after restocking" do
    order, box, record = ship_and_return(
      order_number: "ORD-RST-005",
      lines: [ [ products(:one), 5 ] ]
    )
    Shipping::ReturnRestocker.new(record).call
    quantity = stocks(:a_001).reload.quantity

    expect(record.destroy).to be(false)
    expect(record.errors[:base]).to include("在庫戻し済みの返品は取り消せません")
    expect(ShipmentReturn.exists?(record.id)).to be(true)
    expect(box.reload.status).to eq("returned")
    expect(order.reload.status).to eq("fully_returned")
    expect(stocks(:a_001).reload.quantity).to eq(quantity)
  end

  it "still allows cancelling the return before restocking" do
    _order, box, record = ship_and_return(
      order_number: "ORD-RST-006",
      lines: [ [ products(:one), 5 ] ]
    )

    expect(record.cancellable?).to be(true)
    expect(record.destroy).to be_truthy
    expect(box.reload.status).to eq("shipped")
  end

  it "rejects restocking a box with no items and does not mark it restocked" do
    order = create_order_with_line(order_number: "ORD-RST-007", product: products(:one),
                                   quantity: 1)
    box = ShipmentBox.create!(
      order: order, packing_run: PackingRun.create!, sequence: 1,
      delivery_type: "normal", slip_number: "DSP-RST-007-01", status: "shipped"
    )
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))

    expect {
      Shipping::ReturnRestocker.new(record).call
    }.to raise_error(Shipping::ReturnRestocker::EmptyBox, /箱の中身が無い/)
    expect(record.reload.restocked_at).to be_nil
  end

  it "rolls back every stock when recreating a missing lot fails" do
    data = create_stocked_product(code: "SKU-RST-MISSING", quantity: 3,
                                  shelf: shelves(:a002_001))
    data[:stock].update!(expiry_date: Date.new(2027, 1, 31))
    _order, _box, record = ship_and_return(
      order_number: "ORD-RST-008",
      lines: [ [ products(:one), 5 ], [ data[:product], 3 ] ]
    )
    # 元のロット行が無い状態を再現する（賞味期限が変わり、元の期限の行が消えた）
    data[:stock].update!(expiry_date: Date.new(2027, 2, 28))
    # 再作成するロットの数量を整数上限にし、集計（product_variant_stocks）への
    # 同期で実失敗させる。負数はDB制約で作れないため上限超過を使う
    # （在庫はC2対象のため、モックではなく実DBで状態検証する）
    data[:stock].update!(quantity: 1)
    missing_item = _box.items.find { |item| item.source_shelf_id == shelves(:a002_001).id }
    missing_item.update_column(:quantity, 2_147_483_647)

    expect {
      Shipping::ReturnRestocker.new(record).call
    }.to raise_error(ActiveModel::RangeError)
    # 先に処理された既存ロットへの加算も巻き戻る
    expect(stocks(:a_001).reload.quantity).to eq(5)
    expect(record.reload.restocked_at).to be_nil
  end
end
