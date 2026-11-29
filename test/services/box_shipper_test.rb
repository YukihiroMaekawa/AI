# frozen_string_literal: true

require "test_helper"

# 出庫処理: 箱単位で在庫数・引当済み数を減らし、全箱出庫で注文を出荷済にする
class BoxShipperTest < ActiveSupport::TestCase
  # 引当→箱割りまで済んだ注文と、その在庫を返す。
  # 在庫は棚 a001_001 に 100 個。volume_rate を渡すと複数箱に分かれる。
  def build_packed_order(number:, quantity:, volume_rate: nil)
    product = Product.create!(code: "BS-P", name: "出庫テスト商品", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              volume_rate: volume_rate)
    stocked = create_stocked_product(code: product.code, quantity: 100,
                                     shelf: shelves(:a001_001), product: product)
    order = create_order_with_line(order_number: number, product: product, quantity: quantity)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    [ order.reload, stocked[:stock] ]
  end

  def inspect_all(order)
    order.allocations.update_all(inspected_at: Time.current)
  end

  # コントローラと同じく、リクエストごとに箱を読み直してから出庫する
  def ship(box)
    BoxShipper.new(ShipmentBox.find(box.id)).ship!
  end

  test "shipping a box reduces both stock quantity and allocated quantity" do
    order, stock = build_packed_order(number: "ORD-BS-001", quantity: 3)
    assert_equal 3, stock.reload.allocated_quantity
    inspect_all(order)
    box = order.shipment_boxes.first

    BoxShipper.new(box).ship!

    assert_equal 97, stock.reload.quantity
    assert_equal 0, stock.allocated_quantity
    assert_equal "shipped", box.reload.status
    assert box.shipped_at.present?
    assert_equal "shipped", order.reload.status
  end

  test "shipping one of two boxes keeps the order packed and leaves the rest allocated" do
    order, stock = build_packed_order(number: "ORD-BS-002", quantity: 6, volume_rate: 20)
    inspect_all(order)
    first, second = order.shipment_boxes.ordered
    assert_equal [ 5, 1 ], [ first, second ].map { |box| box.items.sum(&:quantity) }

    ship(first)

    assert_equal "packed", order.reload.status
    assert_equal "shipped", first.reload.status
    assert_equal "packed", second.reload.status
    assert_equal 95, stock.reload.quantity
    assert_equal 1, stock.allocated_quantity
  end

  test "shipping every box marks the order as shipped" do
    order, _stock = build_packed_order(number: "ORD-BS-003", quantity: 6, volume_rate: 20)
    inspect_all(order)

    order.shipment_boxes.ordered.each { |box| ship(box) }

    assert_equal "shipped", order.reload.status
    assert order.shipment_boxes.all?(&:shipped?)
  end

  # 回帰テスト: 関連ロード済みの order を起点に、別オブジェクトとして
  # 読み直した箱を同一プロセスで連続出庫しても、注文が出荷済になること。
  # （以前はメモリ上の関連を見て判定していたため、DB上は全箱出庫済でも
  #   注文が箱割り済のまま残ることがあった）
  test "shipping all boxes from a preloaded order association marks the order as shipped" do
    order, _stock = build_packed_order(number: "ORD-BS-007", quantity: 6, volume_rate: 20)
    inspect_all(order)
    order.shipment_boxes.load
    boxes = order.shipment_boxes.ordered.to_a
    assert boxes.all? { |box| box.order.equal?(order) }, "前提: 箱の order は関連ロード済みの order と同一オブジェクト"

    boxes.each { |box| BoxShipper.new(box).ship! }

    assert order.shipment_boxes.reload.all?(&:shipped?)
    assert_equal "shipped", order.reload.status
  end

  test "a box whose items are not inspected cannot be shipped" do
    order, stock = build_packed_order(number: "ORD-BS-004", quantity: 3)
    box = order.shipment_boxes.first

    assert_raises(BoxShipper::NotInspected) { BoxShipper.new(box).ship! }

    assert_equal "packed", box.reload.status
    assert_equal "packed", order.reload.status
    assert_equal 100, stock.reload.quantity
    assert_equal 3, stock.allocated_quantity
  end

  test "an already shipped box cannot be shipped again" do
    order, stock = build_packed_order(number: "ORD-BS-005", quantity: 3)
    inspect_all(order)
    box = order.shipment_boxes.first
    BoxShipper.new(box).ship!

    assert_raises(BoxShipper::NotPacked) { BoxShipper.new(box.reload).ship! }

    assert_equal 97, stock.reload.quantity
    assert_equal 0, stock.allocated_quantity
  end

  test "insufficient stock raises and leaves the box packed" do
    order, stock = build_packed_order(number: "ORD-BS-006", quantity: 3)
    inspect_all(order)
    box = order.shipment_boxes.first
    # 引当後に在庫が減ったケースを再現する（バリデーションを介さず直接書き換え）
    stock.update_columns(quantity: 2)

    assert_raises(BoxShipper::InsufficientStock) { BoxShipper.new(box).ship! }

    assert_equal "packed", box.reload.status
    assert_equal "packed", order.reload.status
    assert_equal 3, stock.reload.allocated_quantity
  end
end
