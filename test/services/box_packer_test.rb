# frozen_string_literal: true

require "test_helper"

# 箱割り: 配送種別ごとに分け、容積率100を溢れたら次の箱にする
class BoxPackerTest < ActiveSupport::TestCase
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
      Stock.create!(product: product, shelf: shelves(:a001_001), quantity: 100)
      order.order_lines.build(product: product, quantity: quantity)
    end
    order.save!
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  test "splits boxes by delivery type with sequential slip numbers" do
    normal = build_product(code: "BP-N")
    mail = build_product(code: "BP-M", mail: true)
    cool = build_product(code: "BP-C", cool: true)
    order = build_order([ [ normal, 2 ], [ mail, 1 ], [ cool, 1 ] ], number: "ORD-BP-001")

    BoxPacker.new(order).pack!

    assert_equal "packed", order.reload.status
    boxes = order.shipment_boxes.ordered
    assert_equal %w[normal mail cool], boxes.map(&:delivery_type)
    assert_equal "#{order.slip_number}-01", boxes[0].slip_number
    assert_equal "#{order.slip_number}-02", boxes[1].slip_number
    assert_equal "#{order.slip_number}-03", boxes[2].slip_number
  end

  test "volume overflow starts a new box and can split one allocation" do
    product = build_product(code: "BP-V", volume_rate: 20) # 1箱5個まで
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-002")

    BoxPacker.new(order).pack!

    boxes = order.shipment_boxes.ordered
    assert_equal 2, boxes.size
    assert_equal [ 5, 1 ], boxes.map { |box| box.items.sum(&:quantity) }
    # 元の引当は1件のまま、箱明細で 5 + 1 に分かれる
    assert_equal 1, order.allocations.count
    assert_equal boxes[0].items.first.allocation, boxes[1].items.first.allocation
  end

  test "products without a volume rate ride along in the same box" do
    rated = build_product(code: "BP-R", volume_rate: 50)
    unrated = build_product(code: "BP-U")
    order = build_order([ [ rated, 2 ], [ unrated, 30 ] ], number: "ORD-BP-003")

    BoxPacker.new(order).pack!

    assert_equal 1, order.shipment_boxes.count
    assert_equal 32, order.shipment_boxes.first.items.sum(&:quantity)
  end

  test "packing requires an allocated order" do
    order = build_order([ [ build_product(code: "BP-X"), 1 ] ], number: "ORD-BP-004")
    BoxPacker.new(order).pack!
    assert_raises(BoxPacker::InvalidStatus) { BoxPacker.new(order.reload).pack! }
  end

  test "unpack returns the order to allocated and removes boxes" do
    order = build_order([ [ build_product(code: "BP-Y"), 1 ] ], number: "ORD-BP-005")
    BoxPacker.new(order).pack!
    BoxPacker.new(order.reload).unpack!
    assert_equal "allocated", order.reload.status
    assert_equal 0, order.shipment_boxes.count
  end

  test "shipping one box keeps the order packed until every box is shipped" do
    product = build_product(code: "BP-S", volume_rate: 20)
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-006")
    BoxPacker.new(order).pack!
    order.allocations.update_all(inspected_at: Time.current)

    first, second = order.shipment_boxes.ordered
    BoxShipper.new(first).ship!
    assert_equal "packed", order.reload.status
    BoxShipper.new(second).ship!
    assert_equal "shipped", order.reload.status
    stock = Stock.find_by(product: product)
    assert_equal 94, stock.quantity
    assert_equal 0, stock.allocated_quantity
  end
end
