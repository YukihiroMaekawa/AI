# frozen_string_literal: true

require "rails_helper"

# 返品ステータスの連動: 箱は出庫済→返品済、注文は箱の状態から
# 一部出荷済み／出荷済／一部返品／全返品を導出する。出庫と返品が混在するケースを厚めに見る。
RSpec.describe "Order return statuses" do
  # 引当→箱割り→検品済みの注文を作る。volume_rate 20・数量6で2箱に分かれる。
  def build_packed_order(number:, quantity: 6, volume_rate: 20)
    product = Product.create!(code: "RS-#{number}", name: "返品ステータス商品", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              volume_rate: volume_rate)
    create_stocked_product(code: product.code, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    order = create_order_with_line(order_number: number, product: product, quantity: quantity)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    order.reload
  end

  def ship(box)
    Shipping::BoxShipper.new(ShipmentBox.find(box.id)).call
  end

  def register_return(box)
    ShipmentReturn.create!(shipment_box: ShipmentBox.find(box.id),
                           return_reason: return_reasons(:defective))
  end

  it "single box: return makes the order fully_returned, cancel restores shipped" do
    order = build_packed_order(number: "ORD-RS-001", quantity: 3, volume_rate: nil)
    box = order.shipment_boxes.first
    ship(box)
    expect(order.reload.status).to eq("shipped")

    record = register_return(box)
    expect(box.reload.status).to eq("returned")
    expect(order.reload.status).to eq("fully_returned")

    record.destroy!
    expect(box.reload.status).to eq("shipped")
    expect(order.reload.status).to eq("shipped")
  end

  it "two boxes: partial then full return, and cancellations walk the status back" do
    order = build_packed_order(number: "ORD-RS-002")
    first, second = order.shipment_boxes.ordered
    ship(first)
    ship(second)
    expect(order.reload.status).to eq("shipped")

    first_record = register_return(first)
    expect(order.reload.status).to eq("partially_returned")

    second_record = register_return(second)
    expect(order.reload.status).to eq("fully_returned")

    second_record.destroy!
    expect(order.reload.status).to eq("partially_returned")

    first_record.destroy!
    expect(order.reload.status).to eq("shipped")
  end

  it "return while another box is still packed makes the order partially_shipped until shipping completes" do
    order = build_packed_order(number: "ORD-RS-003")
    first, second = order.shipment_boxes.ordered

    ship(first)
    register_return(first)
    # 未出庫の箱と返品済みの箱が混在する間は一部出荷済み
    expect(order.reload.status).to eq("partially_shipped")

    ship(second)
    # 全箱出庫完了し、返品済みが混ざるので一部返品になる
    expect(order.reload.status).to eq("partially_returned")
  end

  it "cancelling the return before shipping completes keeps the order partially_shipped" do
    order = build_packed_order(number: "ORD-RS-004")
    first, _second = order.shipment_boxes.ordered

    ship(first)
    record = register_return(first)
    record.destroy!

    expect(first.reload.status).to eq("shipped")
    expect(order.reload.status).to eq("partially_shipped")
  end

  it "a returned box cannot be shipped again" do
    order = build_packed_order(number: "ORD-RS-005", quantity: 3, volume_rate: nil)
    box = order.shipment_boxes.first
    ship(box)
    register_return(box)

    expect { ship(box) }.to raise_error(Shipping::BoxShipper::NotPacked)
  end

  it "unpack is rejected when a returned box exists" do
    order = build_packed_order(number: "ORD-RS-006")
    first, _second = order.shipment_boxes.ordered
    ship(first)
    register_return(first)
    expect(order.reload.status).to eq("partially_shipped")

    expect { Shipping::BoxUnpacker.new(order).call }.to raise_error(Shipping::BoxPacker::AlreadyShipped)
    expect(order.shipment_boxes.count).to eq(2)
  end

  it "refresh_status_from_boxes! does not touch orders before packing or cancelled ones" do
    order = build_packed_order(number: "ORD-RS-007", quantity: 3, volume_rate: nil)
    box = order.shipment_boxes.first
    ship(box)
    register_return(box)
    expect(order.reload.status).to eq("fully_returned")

    order.update!(status: "cancelled")
    order.refresh_status_from_boxes!
    expect(order.reload.status).to eq("cancelled")
  end

  it "partially/fully returned orders are not overdue" do
    today = Date.new(2026, 12, 25)
    %w[partially_returned fully_returned].each_with_index do |status, i|
      order = create_order_with_line(order_number: "ORD-RS-10#{i}", product: products(:one),
                                     quantity: 1, delivery_date: Date.new(2026, 12, 20))
      order.update!(status: status)
      expect(order.overdue?(today)).to be_falsey
      expect(Order.overdue(today)).not_to include(order)
    end
  end

  it "status labels cover the new statuses" do
    expect(Order::STATUSES["partially_shipped"]).to eq("一部出荷済み")
    expect(Order::STATUSES["partially_returned"]).to eq("一部返品")
    expect(Order::STATUSES["fully_returned"]).to eq("全返品")
    expect(ShipmentBox::STATUSES["returned"]).to eq("返品済")
  end
end
