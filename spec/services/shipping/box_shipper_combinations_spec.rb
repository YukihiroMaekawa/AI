# frozen_string_literal: true

require "rails_helper"

# 出庫の複合条件（C2相当）: 在庫不足の複合条件
# （在庫数 < 出庫数 ／ 在庫数 < 引当済み数）の片方だけが成り立つケースと、
# 複数明細の箱での検品状態・不足の組み合わせを固定する。
# 基本の検証は box_shipper_spec / box_shipper_shortage_spec が担う。
RSpec.describe "Shipping::BoxShipper combinations" do
  # lines は [product, quantity, shelf] の配列。引当→箱割りまで済ませて返す
  def build_packed_order(lines, number:)
    order = Order.new(
      payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: number, recipient_name: "出庫太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    lines.each do |product, quantity, shelf|
      create_stocked_product(code: product.sku, quantity: 100, shelf: shelf, product: product)
      order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    end
    order.save!
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload
  end

  def stock_of(product)
    Stock.find_by!(product_variant: product)
  end

  it "raises when quantity covers this box but is below the allocated total (disposal cut-in)" do
    product = create_product(code: "BSC-1", volume_rate: 20) # 10個で2箱（5+5）
    order = build_packed_order([ [ product, 10, shelves(:a001_001) ] ], number: "ORD-BSC-001")
    order.allocations.update_all(inspected_at: Time.current)
    stock = stock_of(product)
    stock.update!(quantity: 10) # 在庫数 = 引当済み数 = 10 の状態にする

    # 引当済み分へ3個食い込む廃棄: 在庫数7 < 引当済み数10。
    # 1箱目の出庫数5は在庫数でまかなえるが、引当済み数に届かないためエラー
    Inventory::StockDisposer.new(stock).call(reason: disposal_reasons(:damaged), quantity: 3)
    expect(stock.reload.quantity).to eq(7)

    box = order.shipment_boxes.ordered.first
    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::InsufficientStock, /在庫数7、引当済み数10、出庫数5/)

    expect(box.reload.status).to eq("packed")
    expect(stock.reload.quantity).to eq(7)
    expect(stock.allocated_quantity).to eq(10)
  end

  it "raises when quantity is below the item quantity but not below the allocated quantity" do
    product = create_product(code: "BSC-2")
    order = build_packed_order([ [ product, 3, shelves(:a001_001) ] ], number: "ORD-BSC-002")
    order.allocations.update_all(inspected_at: Time.current)
    stock = stock_of(product)
    # 引当済み数が外部要因で減った状態を再現する（在庫数2 < 出庫数3、在庫数2 = 引当済み数2）
    stock.update_columns(quantity: 2, allocated_quantity: 2)

    box = order.shipment_boxes.first
    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::InsufficientStock, /在庫数2、引当済み数2、出庫数3/)

    expect(box.reload.status).to eq("packed")
    expect(order.reload.status).to eq("packed")
  end

  it "a box with only some items inspected cannot be shipped and changes nothing" do
    product_a = create_product(code: "BSC-A")
    product_b = create_product(code: "BSC-B")
    order = build_packed_order(
      [ [ product_a, 2, shelves(:a001_001) ], [ product_b, 2, shelves(:a001_002) ] ],
      number: "ORD-BSC-003"
    )
    box = order.shipment_boxes.first
    expect(box.items.count).to eq(2)
    # 片方の明細だけ検品済みにする
    order.allocations.find_by!(stock: stock_of(product_a)).update!(inspected_at: Time.current)

    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::NotInspected)

    expect(box.reload.status).to eq("packed")
    expect(stock_of(product_a).quantity).to eq(100)
    expect(stock_of(product_a).allocated_quantity).to eq(2)
    expect(stock_of(product_b).quantity).to eq(100)
    expect(stock_of(product_b).allocated_quantity).to eq(2)
  end

  it "a shortage on the second item rolls back the first item's decrement" do
    product_a = create_product(code: "BSC-C")
    product_b = create_product(code: "BSC-D")
    order = build_packed_order(
      [ [ product_a, 2, shelves(:a001_001) ], [ product_b, 2, shelves(:a001_002) ] ],
      number: "ORD-BSC-004"
    )
    box = order.shipment_boxes.first
    order.allocations.update_all(inspected_at: Time.current)
    # 2番目に処理される在庫だけ不足させる
    stock_of(product_b).update_columns(quantity: 1)

    expect {
      Shipping::BoxShipper.new(box).call
    }.to raise_error(Shipping::BoxShipper::InsufficientStock)

    expect(box.reload.status).to eq("packed")
    expect(stock_of(product_a).quantity).to eq(100)
    expect(stock_of(product_a).allocated_quantity).to eq(2)
    expect(stock_of(product_b).quantity).to eq(1)
    expect(stock_of(product_b).allocated_quantity).to eq(2)
  end
end
