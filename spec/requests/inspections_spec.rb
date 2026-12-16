# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inspections" do
  def packed_order
    create_packed_order(
      order_number: "ORD-CHK-001", product: products(:one), quantity: 25,
      recipient_name: "検品太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  def check_params(allocation)
    { slip_code: allocation.qr_payload, shelf_code: allocation.stock.shelf.qr_payload }
  end

  it "scanning matching slip and shelf QRs marks the line inspected and completes when all done" do
    order = packed_order
    box = order.shipment_boxes.first
    allocations = box.allocations.order(:id)
    expect(allocations.count).to eq(2)

    post inspection_check_shipment_box_path(box), params: check_params(allocations.first), as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ok")
    expect(body["ok"]).to be(true)
    expect(allocations.first.reload.inspected_at).to be_present
    expect(body["inspection"]["completed"]).to eq(false)

    post inspection_check_shipment_box_path(box), params: check_params(allocations.last), as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ok")
    expect(body["inspection"]["completed"]).to eq(true)
  end

  it "slip QR from another order is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    other = create_order_with_line(
      order_number: "ORD-CHK-002", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(other, warehouse: warehouses(:main)).call
    foreign_alloc = other.allocations.first

    post inspection_check_shipment_box_path(box), params: check_params(foreign_alloc), as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ng")
    expect(body["ok"]).to be(false)
    expect(body["message"]).to include("別の注文")
    expect(order.allocations.reload.size).to be_positive
    expect(order.allocations.all? { |a| a.inspected_at.nil? }).to be_truthy
  end

  it "shelf QR of a different shelf is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    alloc = box.allocations.first
    other_shelf = (Shelf.where(location: locations(:a001)) - [ alloc.stock.shelf ]).first

    post inspection_check_shipment_box_path(box),
         params: { slip_code: alloc.qr_payload, shelf_code: other_shelf.qr_payload }, as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ng")
    expect(body["message"]).to include("棚が一致しません")
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "tampered slip location code is rejected" do
    order = packed_order
    box = order.shipment_boxes.first
    alloc = box.allocations.first
    code = alloc.qr_payload.sub("A001", "A999")
    post inspection_check_shipment_box_path(box),
         params: { slip_code: code, shelf_code: alloc.stock.shelf.qr_payload }, as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ng")
  end

  it "malformed codes are rejected and rescanning an inspected line stays ok" do
    order = packed_order
    box = order.shipment_boxes.first
    post inspection_check_shipment_box_path(box),
         params: { slip_code: "GARBAGE", shelf_code: "GARBAGE" }, as: :json
    expect(JSON.parse(response.body)["result"]).to eq("ng")

    alloc = box.allocations.first
    post inspection_check_shipment_box_path(box), params: check_params(alloc), as: :json
    expect(JSON.parse(response.body)["result"]).to eq("ok")
    first_time = alloc.reload.inspected_at
    post inspection_check_shipment_box_path(box), params: check_params(alloc), as: :json
    expect(JSON.parse(response.body)["result"]).to eq("ok")
    expect(alloc.reload.inspected_at.to_i).to eq(first_time.to_i)
  end

  it "lookup returns the target line for a slip QR without marking it inspected" do
    order = packed_order
    box = order.shipment_boxes.first
    alloc = box.allocations.order(:id).first

    post inspection_lookup_shipment_box_path(box), params: { slip_code: alloc.qr_payload }, as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ok")
    expect(body["line"]["allocation_id"]).to eq(alloc.id)
    expect(body["line"]["sku"]).to eq(alloc.stock.product_variant.sku)
    expect(alloc.reload.inspected_at).to be_nil
  end

  it "lookup rejects a slip QR from another order and a malformed code" do
    order = packed_order
    box = order.shipment_boxes.first
    other = create_order_with_line(
      order_number: "ORD-CHK-003", product: products(:one), quantity: 1,
      recipient_name: "他人", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 21), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(other, warehouse: warehouses(:main)).call

    post inspection_lookup_shipment_box_path(box),
         params: { slip_code: other.allocations.first.qr_payload }, as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ng")
    expect(body["line"]).to be_nil

    post inspection_lookup_shipment_box_path(box), params: { slip_code: "GARBAGE" }, as: :json
    body = JSON.parse(response.body)
    expect(body["result"]).to eq("ng")
    expect(body["line"]).to be_nil
  end

  it "inspection page carries the variant label (color and size) per line" do
    variant = create_product(code: "VAR-LBL-INSP", name: "洋服", color: "白", size: "100",
                             volume_rate: 20)
    create_stocked_product(code: variant.sku, quantity: 10,
                           shelf: shelves(:a001_001), product: variant)
    order = create_packed_order(
      order_number: "ORD-CHK-LBL", product: variant, quantity: 2,
      recipient_name: "検品太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )

    get inspection_shipment_box_path(order.shipment_boxes.first)

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"variant_label":"白 100"')
  end

  it "inspection page requires a packed order" do
    order = orders(:ord_001) # pending
    box = ShipmentBox.create!(order: order, sequence: 1, delivery_type: "normal",
                                       slip_number: "DSP-TEST-01", status: "packed",
                                       packing_run: PackingRun.create!)
    get inspection_shipment_box_path(box)
    expect(response).to redirect_to(packings_path)
    follow_redirect!
    expect(response.body).to include("検品は箱割り済みの注文のみ可能です")
  end
end
