# frozen_string_literal: true

require "rails_helper"

# 一部出荷済み（partially_shipped）: 未出庫の箱と出庫済み・返品済みの箱が
# 混在する間だけ現れる導出ステータス。出庫・返品・返品取消・ポイント付与・
# 箱割り取消・遅延判定との組み合わせ（在庫・お金に触れるためC2相当）を固定する。
RSpec.describe "Order partially_shipped status" do
  # 価格付き商品（税抜91円・税率10%で1個税込100円）で引当→箱割り→検品済みの注文を作る。
  # volume_rate 20・数量6で2箱に分かれる（5個+1個）。
  def build_packed_order(number:, quantity: 6, volume_rate: 20, delivery_date: Date.new(2026, 12, 20))
    product = create_stocked_product(code: "PS-#{number}", quantity: 100, price: 91, tax_rate: 10,
                                     shelf: shelves(:a001_001), volume_rate: volume_rate)[:product]
    order = create_order_with_line(order_number: number, product: product, quantity: quantity,
                                   delivery_date: delivery_date)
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

  context "shipping one of two boxes" do
    let(:order) { build_packed_order(number: "ORD-PS-001") }
    let(:first) { order.shipment_boxes.ordered.first }
    let(:second) { order.shipment_boxes.ordered.second }

    it "makes the order partially_shipped" do
      expect(order.status).to eq("packed")

      ship(first)

      expect(order.reload.status).to eq("partially_shipped")
      expect(order.status_label).to eq("一部出荷済み")
    end

    it "does not earn points, record sales or count cumulative amount yet" do
      ship(first)

      # ポイント付与・売上計上・累計購入金額は出荷完了時のみ（一部出荷済みでは数えない）
      expect(order.reload.earned_points).to eq(0)
      expect(SalesRecord.where(order_number: order.order_number)).to be_empty
      expect(Customers::CustomerRank.cumulative_amount(order.customer)).to eq(0)
    end

    it "earns points once when the last box ships" do
      ship(first)
      ship(second)

      expect(order.reload.status).to eq("shipped")
      # 税込600円 × ランク1の1% = 6pt を完了時に1回だけ付与する
      expect(order.earned_points).to eq(6)
    end

    it "records the sale and cumulative amount when the last box ships" do
      ship(first)
      ship(second)

      # 売上も完了時に明細単位で1件だけ計上する
      sales = SalesRecord.where(order_number: order.order_number, kind: "sale")
      expect(sales.count).to eq(1)
      expect(sales.sole.amount_including_tax).to eq(600)
      expect(Customers::CustomerRank.cumulative_amount(order.customer)).to eq(600)
    end
  end

  it "a single-box order goes straight to shipped, never partially_shipped" do
    order = build_packed_order(number: "ORD-PS-002", quantity: 3, volume_rate: nil)
    expect(order.shipment_boxes.size).to eq(1)

    ship(order.shipment_boxes.first)

    expect(order.reload.status).to eq("shipped")
  end

  it "returning the shipped box while another is packed stays partially_shipped" do
    order = build_packed_order(number: "ORD-PS-003")
    first, second = order.shipment_boxes.ordered

    ship(first)
    record = register_return(first)
    # 返品済みの箱は出庫を経ているため、未出庫の箱との混在は一部出荷済み
    expect(order.reload.status).to eq("partially_shipped")
    expect(order.earned_points).to eq(0)

    record.destroy!
    expect(order.reload.status).to eq("partially_shipped")

    register_return(first)
    ship(second)
    # 全箱出庫完了し、返品済みが混ざるので一部返品になり、この時点で付与する
    expect(order.reload.status).to eq("partially_returned")
    expect(order.earned_points).to eq(6)
  end

  it "walking every box to returned passes through partially_shipped to fully_returned" do
    order = build_packed_order(number: "ORD-PS-004")
    first, second = order.shipment_boxes.ordered

    ship(first)
    expect(order.reload.status).to eq("partially_shipped")
    register_return(first)
    expect(order.reload.status).to eq("partially_shipped")

    ship(second)
    expect(order.reload.status).to eq("partially_returned")

    register_return(second)
    expect(order.reload.status).to eq("fully_returned")
    expect(order.earned_points).to eq(6)
  end

  it "unpack is rejected while partially_shipped and keeps the boxes" do
    order = build_packed_order(number: "ORD-PS-005")
    ship(order.shipment_boxes.ordered.first)
    expect(order.reload.status).to eq("partially_shipped")

    expect { Shipping::BoxUnpacker.new(order).call }.to raise_error(Shipping::BoxPacker::AlreadyShipped)
    expect(order.reload.status).to eq("partially_shipped")
    expect(order.shipment_boxes.count).to eq(2)
  end

  it "a partially_shipped order cannot be edited" do
    order = build_packed_order(number: "ORD-PS-006")
    ship(order.shipment_boxes.ordered.first)
    expect(order.reload.status).to eq("partially_shipped")

    expect(order.update(recipient_name: "変更先")).to be_falsey
    expect(order.reload.recipient_name).not_to eq("変更先")
  end

  it "a partially_shipped order past its delivery date is overdue" do
    order = build_packed_order(number: "ORD-PS-007", delivery_date: Date.new(2026, 12, 20))
    ship(order.shipment_boxes.ordered.first)
    expect(order.reload.status).to eq("partially_shipped")

    today = Date.new(2026, 12, 25)
    expect(order.overdue?(today)).to be_truthy
    expect(Order.overdue(today)).to include(order)

    ship(order.shipment_boxes.ordered.last)
    expect(order.reload.status).to eq("shipped")
    expect(order.overdue?(today)).to be_falsey
    expect(Order.overdue(today)).not_to include(order)
  end

  it "dashboard breakdown counts partially_shipped separately from shipped" do
    shipped_before = Order.shipped.count
    order = build_packed_order(number: "ORD-PS-008")
    ship(order.shipment_boxes.ordered.first)
    expect(order.reload.status).to eq("partially_shipped")

    stats = Reports::DashboardStats.new
    breakdown = stats.status_breakdown.to_h { |row| [ row[:status], row[:value] ] }
    expect(breakdown["partially_shipped"]).to eq(1)
    # 一部出荷済みは出荷済の件数には数えない
    expect(breakdown["shipped"]).to eq(shipped_before)
    expect(stats.stats[:shipped_orders]).to eq(shipped_before)
  end

  it "status options include partially_shipped" do
    expect(Order.status_options.map { |option| option[:value] }).to include("partially_shipped")
  end
end
