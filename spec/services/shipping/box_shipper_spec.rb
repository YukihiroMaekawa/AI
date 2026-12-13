# frozen_string_literal: true

require "rails_helper"

# 出庫処理: 箱単位で在庫数・引当済み数を減らし、全箱出庫で注文を出荷済にする
RSpec.describe Shipping::BoxShipper do
  # 引当→箱割りまで済んだ注文と、その在庫を返す。
  # 在庫は棚 a001_001 に 100 個。volume_rate を渡すと複数箱に分かれる。
  def build_packed_order(number:, quantity:, volume_rate: nil)
    product = Product.create!(code: "BS-P", name: "出庫テスト商品", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              volume_rate: volume_rate)
    stocked = create_stocked_product(code: product.code, quantity: 100,
                                     shelf: shelves(:a001_001), product: product)
    order = create_order_with_line(order_number: number, product: product, quantity: quantity)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    [ order.reload, stocked[:stock] ]
  end

  def inspect_all(order)
    order.allocations.update_all(inspected_at: Time.current)
  end

  # コントローラと同じく、リクエストごとに箱を読み直してから出庫する
  def ship(box)
    Shipping::BoxShipper.new(ShipmentBox.find(box.id)).call
  end

  it "shipping a box reduces both stock quantity and allocated quantity" do
    order, stock = build_packed_order(number: "ORD-BS-001", quantity: 3)
    expect(stock.reload.allocated_quantity).to eq(3)
    inspect_all(order)
    box = order.shipment_boxes.first

    Shipping::BoxShipper.new(box).call

    expect(stock.reload.quantity).to eq(97)
    expect(stock.allocated_quantity).to eq(0)
    expect(box.reload.status).to eq("shipped")
    expect(box.shipped_at).to be_present
    expect(order.reload.status).to eq("shipped")
  end

  it "shipping one of two boxes makes the order partially_shipped and leaves the rest allocated" do
    order, stock = build_packed_order(number: "ORD-BS-002", quantity: 6, volume_rate: 20)
    inspect_all(order)
    first, second = order.shipment_boxes.ordered
    expect([ first, second ].map { |box| box.items.sum(&:quantity) }).to eq([ 5, 1 ])

    ship(first)

    expect(order.reload.status).to eq("partially_shipped")
    expect(first.reload.status).to eq("shipped")
    expect(second.reload.status).to eq("packed")
    expect(stock.reload.quantity).to eq(95)
    expect(stock.allocated_quantity).to eq(1)
  end

  it "shipping every box marks the order as shipped" do
    order, _stock = build_packed_order(number: "ORD-BS-003", quantity: 6, volume_rate: 20)
    inspect_all(order)

    order.shipment_boxes.ordered.each { |box| ship(box) }

    expect(order.reload.status).to eq("shipped")
    expect(order.shipment_boxes.size).to be_positive
    expect(order.shipment_boxes.all?(&:shipped?)).to be_truthy
  end

  # 回帰テスト: 関連ロード済みの order を起点に、別オブジェクトとして
  # 読み直した箱を同一プロセスで連続出庫しても、注文が出荷済になること。
  # （以前はメモリ上の関連を見て判定していたため、DB上は全箱出庫済でも
  #   注文が箱割り済のまま残ることがあった）
  it "shipping all boxes from a preloaded order association marks the order as shipped" do
    order, _stock = build_packed_order(number: "ORD-BS-007", quantity: 6, volume_rate: 20)
    inspect_all(order)
    order.shipment_boxes.load
    boxes = order.shipment_boxes.ordered.to_a

    boxes.each { |box| Shipping::BoxShipper.new(box).call }

    expect(order.shipment_boxes.reload.size).to be_positive
    expect(order.shipment_boxes.all?(&:shipped?)).to be_truthy
    expect(order.reload.status).to eq("shipped")
  end

  it "a box whose items are not inspected cannot be shipped" do
    order, stock = build_packed_order(number: "ORD-BS-004", quantity: 3)
    box = order.shipment_boxes.first

    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::NotInspected)

    expect(box.reload.status).to eq("packed")
    expect(order.reload.status).to eq("packed")
    expect(stock.reload.quantity).to eq(100)
    expect(stock.allocated_quantity).to eq(3)
  end

  it "an already shipped box cannot be shipped again" do
    order, stock = build_packed_order(number: "ORD-BS-005", quantity: 3)
    inspect_all(order)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call

    expect {
      Shipping::BoxShipper.new(box.reload).call
    }.to raise_error(Shipping::BoxShipper::NotPacked)

    expect(stock.reload.quantity).to eq(97)
    expect(stock.allocated_quantity).to eq(0)
  end

  it "insufficient stock raises and leaves the box packed" do
    order, stock = build_packed_order(number: "ORD-BS-006", quantity: 3)
    inspect_all(order)
    box = order.shipment_boxes.first
    # 引当後に在庫が減ったケースを再現する（バリデーションを介さず直接書き換え）
    stock.update_columns(quantity: 2)

    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::InsufficientStock)

    expect(box.reload.status).to eq("packed")
    expect(order.reload.status).to eq("packed")
    expect(stock.reload.allocated_quantity).to eq(3)
  end
end
