# frozen_string_literal: true

require "rails_helper"

# 箱割り画面（PackingListController）の一覧表示と個別箱割り・取消の統合テスト。
RSpec.describe "Packing list" do
  def allocated_order(number, quantity: 2)
    create_allocated_order(
      order_number: number, product: products(:one), quantity: quantity,
      recipient_name: "箱割り太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "index lists allocated orders without boxes and packed orders with boxes" do
    allocated_order("ORD-PK-001")
    packed = allocated_order("ORD-PK-002")
    BoxPacker.new(packed).pack!
    slip_number = packed.reload.shipment_boxes.first.slip_number

    get packings_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"packings/index"')
    expect(response.body).to include('"order_number":"ORD-PK-001"')
    expect(response.body).to include('"boxes":[]')
    expect(response.body).to include('"packable":true')
    expect(response.body).to include('"order_number":"ORD-PK-002"')
    expect(response.body).to include('"packable":false')
    expect(response.body).to include(slip_number)
  end

  it "pack action packs an allocated order and reports it" do
    order = allocated_order("ORD-PK-003")

    post pack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("packed")
    follow_redirect!
    expect(response.body).to include('"packed":["ORD-PK-003"]')
  end

  it "pack action reports failure for a pending order" do
    post pack_packing_path(orders(:ord_001))
    expect(response).to redirect_to(packings_path)
    expect(orders(:ord_001).reload.status).to eq("pending")
    follow_redirect!
    expect(response.body).to include('"failed":[{"order_number":"ORD-2026-001"')
    expect(response.body).to include("引当済みの注文のみ箱割りできます")
  end

  it "unpack action returns a packed order to allocated" do
    order = allocated_order("ORD-PK-004")
    BoxPacker.new(order).pack!

    post unpack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("allocated")
    expect(order.shipment_boxes.count).to eq(0)
  end

  it "unpack action rejects an order that is not packed" do
    order = allocated_order("ORD-PK-005")

    post unpack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("allocated")
    follow_redirect!
    expect(response.body).to include("箱割り済みの注文のみ取り消せます")
  end

  it "index issues a constant number of queries regardless of order count" do
    stocked = create_stocked_product(code: "PK-N1", quantity: 100_000)
    5.times do |i|
      create_allocated_order(order_number: "ORD-PK-N1-A#{i}", product: stocked[:product],
                             quantity: 2, warehouse: stocked[:warehouse],
                             delivery_date: Date.new(2026, 12, 20))
      create_packed_order(order_number: "ORD-PK-N1-K#{i}", product: stocked[:product],
                          quantity: 2, warehouse: stocked[:warehouse],
                          delivery_date: Date.new(2026, 12, 20))
    end

    queries = count_sql_queries { get packings_path }
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"order_number":"ORD-PK-N1-K4"')
    # 一括読み込みにより注文件数によらず一定（実測6件）。
    # 注文・箱ごとのクエリ（N+1）が再発すると、この規模でも40件を超える
    expect(queries).to be <= 12, "クエリ数が多すぎます（#{queries}件）: N+1 が再発している可能性があります"
  end
end
