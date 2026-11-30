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
      create_stocked_product(code: product.code, quantity: 100,
                             shelf: shelves(:a001_001), product: product)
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
    # 伝票番号は箱割り時に箱ごとに採番する（日付は箱割り日、連番は通常→メール便→クール便）
    base = "DSP-#{Time.zone.today.strftime('%Y%m%d')}-#{format('%06d', order.id % 1_000_000)}"
    assert_equal "#{base}-01", boxes[0].slip_number
    assert_equal "#{base}-02", boxes[1].slip_number
    assert_equal "#{base}-03", boxes[2].slip_number
  end

  test "allocation alone does not assign slip numbers" do
    order = build_order([ [ build_product(code: "BP-NO"), 1 ] ], number: "ORD-BP-201")

    assert_equal "allocated", order.status
    assert_equal 0, order.shipment_boxes.count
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

  test "unpack requires a packed order" do
    order = build_order([ [ build_product(code: "BP-NP"), 1 ] ], number: "ORD-BP-007")
    assert_equal "allocated", order.status

    assert_raises(BoxPacker::InvalidStatus) { BoxPacker.new(order).unpack! }
    assert_equal "allocated", order.reload.status
  end

  test "unpack is rejected when any box has already shipped" do
    product = build_product(code: "BP-AS", volume_rate: 20) # 6個で2箱になる
    order = build_order([ [ product, 6 ] ], number: "ORD-BP-008")
    BoxPacker.new(order).pack!
    order.allocations.update_all(inspected_at: Time.current)
    BoxShipper.new(order.shipment_boxes.ordered.first).ship!
    assert_equal "packed", order.reload.status

    assert_raises(BoxPacker::AlreadyShipped) { BoxPacker.new(order.reload).unpack! }
    assert_equal "packed", order.reload.status
    assert_equal 2, order.shipment_boxes.count
  end

  test "unpack returns the order to allocated and removes boxes" do
    order = build_order([ [ build_product(code: "BP-Y"), 1 ] ], number: "ORD-BP-005")
    BoxPacker.new(order).pack!
    BoxPacker.new(order.reload).unpack!
    assert_equal "allocated", order.reload.status
    assert_equal 0, order.shipment_boxes.count
  end

  test "individual packing creates one packing run shared by all boxes" do
    normal = build_product(code: "BP-PN")
    mail = build_product(code: "BP-PM", mail: true)
    order = build_order([ [ normal, 2 ], [ mail, 1 ] ], number: "ORD-BP-101")

    assert_difference "PackingRun.count", 1 do
      BoxPacker.new(order).pack!
    end

    runs = order.shipment_boxes.map(&:packing_run).uniq
    assert_equal 1, runs.size
    assert_equal 2, runs.first.boxes_count
    assert_equal 1, runs.first.orders_count
    assert_not runs.first.exported?
  end

  test "unpack deletes the packing run when no boxes remain" do
    order = build_order([ [ build_product(code: "BP-PR"), 1 ] ], number: "ORD-BP-102")
    BoxPacker.new(order).pack!
    run = order.shipment_boxes.first.packing_run

    assert_difference "PackingRun.count", -1 do
      BoxPacker.new(order.reload).unpack!
    end
    assert_nil PackingRun.find_by(id: run.id)
  end

  test "orders packed with the same run keep the run when one order is unpacked" do
    run = PackingRun.create!
    order_a = build_order([ [ build_product(code: "BP-SA"), 1 ] ], number: "ORD-BP-103")
    order_b = build_order([ [ build_product(code: "BP-SB"), 1 ] ], number: "ORD-BP-104")
    BoxPacker.new(order_a).pack!(packing_run: run)
    BoxPacker.new(order_b).pack!(packing_run: run)
    assert_equal 2, run.reload.orders_count

    BoxPacker.new(order_a.reload).unpack!

    assert PackingRun.exists?(run.id)
    assert_equal 1, run.reload.boxes_count
    assert_equal 1, run.orders_count
  end

  test "unpack is allowed even after the slips were exported" do
    order = build_order([ [ build_product(code: "BP-EX"), 1 ] ], number: "ORD-BP-105")
    BoxPacker.new(order).pack!
    order.shipment_boxes.first.packing_run.update!(exported_at: Time.current)

    BoxPacker.new(order.reload).unpack!
    assert_equal "allocated", order.reload.status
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
