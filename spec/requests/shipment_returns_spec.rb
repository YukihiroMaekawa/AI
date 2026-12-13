# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Shipment returns" do
  def shipped_box(order_number: "ORD-RET-201")
    order = create_packed_order(order_number: order_number, product: products(:one),
                                quantity: 25, inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box
  end

  it "registers a return for a shipped box, updating statuses without touching stocks" do
    box = shipped_box
    stock1 = stocks(:a_001)
    stock2 = stocks(:a_002)
    before = [ stock1, stock2 ].map { |s| [ s.reload.quantity, s.allocated_quantity ] }

    expect {
      post shipment_box_return_path(box),
           params: { shipment_return: { return_reason_id: return_reasons(:defective).id } }
    }.to change { ShipmentReturn.count }.by(1)
    expect(response).to redirect_to(shipment_returns_path)

    # 箱は返品済、注文は全ての箱が返品済なので全返品になる
    expect(box.reload.status).to eq("returned")
    expect(box.order.reload.status).to eq("fully_returned")
    after = [ stock1, stock2 ].map { |s| [ s.reload.quantity, s.allocated_quantity ] }
    expect(after).to eq(before)
    expect(box.returned?).to be(true)
  end

  it "records the registration in the audit log" do
    box = shipped_box(order_number: "ORD-RET-202")
    post shipment_box_return_path(box),
         params: { shipment_return: { return_reason_id: return_reasons(:defective).id } }
    log = AuditLog.where(subject_type: "ShipmentReturn").last
    expect(log).to be_present
    expect(log.feature).to eq("returns")
    expect(log.action).to eq("created")
  end

  it "shows the registration form with the box contents" do
    box = shipped_box(order_number: "ORD-RET-203")
    get new_shipment_box_return_path(box)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"shipment_returns/new"')
    expect(response.body).to include(box.slip_number)
    expect(response.body).to include("defective 不良品")
  end

  it "rejects registration for a box that is not shipped" do
    order = create_packed_order(order_number: "ORD-RET-204", product: products(:one),
                                quantity: 5, inspect: true)
    box = order.shipment_boxes.first

    get new_shipment_box_return_path(box)
    expect(response).to redirect_to(shipments_path)

    expect {
      post shipment_box_return_path(box),
           params: { shipment_return: { return_reason_id: return_reasons(:defective).id } }
    }.not_to change { ShipmentReturn.count }
    expect(response).to redirect_to(shipments_path)
  end

  it "rejects a duplicate registration for the same box" do
    box = shipped_box(order_number: "ORD-RET-205")
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))

    get new_shipment_box_return_path(box)
    expect(response).to redirect_to(shipments_path)

    expect {
      post shipment_box_return_path(box),
           params: { shipment_return: { return_reason_id: return_reasons(:customer).id } }
    }.not_to change { ShipmentReturn.count }
  end

  it "rejects registration without a reason" do
    box = shipped_box(order_number: "ORD-RET-206")
    expect {
      post shipment_box_return_path(box), params: { shipment_return: { return_reason_id: "" } }
    }.not_to change { ShipmentReturn.count }
    expect(response).to redirect_to(new_shipment_box_return_path(box))
  end

  it "lists the return history" do
    box = shipped_box(order_number: "ORD-RET-207")
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:wrong_delivery))

    get shipment_returns_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"shipment_returns/index"')
    expect(response.body).to include(box.slip_number)
    expect(response.body).to include("ORD-RET-207")
    expect(response.body).to include("wrong_delivery 誤配送")
  end

  it "cancels a registration and allows registering again" do
    box = shipped_box(order_number: "ORD-RET-208")
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))

    expect {
      delete shipment_return_path(record)
    }.to change { ShipmentReturn.count }.by(-1)
    expect(response).to redirect_to(shipment_returns_path)
    expect(box.reload.returned?).to be(false)
    # 取消で箱は出庫済、注文は出荷済へ戻る
    expect(box.status).to eq("shipped")
    expect(box.order.reload.status).to eq("shipped")

    expect {
      post shipment_box_return_path(box),
           params: { shipment_return: { return_reason_id: return_reasons(:customer).id } }
    }.to change { ShipmentReturn.count }.by(1)
  end

  it "restocks the returned box to the original lots and records the audit log" do
    box = shipped_box(order_number: "ORD-RET-210")
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    expect(stocks(:a_001).reload.quantity).to eq(0)
    expect(stocks(:a_002).reload.quantity).to eq(5)

    post restock_shipment_return_path(record)

    expect(response).to redirect_to(shipment_returns_path)
    expect(stocks(:a_001).reload.quantity).to eq(10)
    expect(stocks(:a_002).reload.quantity).to eq(20)
    expect(record.reload.restocked_at).to be_present

    log = AuditLog.where(subject_type: "ShipmentReturn", action: "restock").last
    expect(log).to be_present
    expect(log.feature).to eq("returns")
    expect(log.field_changes).to have_key("restocked_at")
  end

  it "lists restock state and operation flags in the return history" do
    box = shipped_box(order_number: "ORD-RET-211")
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))

    get shipment_returns_path
    row = inertia_props.fetch("shipment_returns").find { |entry| entry["id"] == record.id }
    expect(row).to include("restocked_at" => nil, "restockable" => true, "cancellable" => true)

    Shipping::ReturnRestocker.new(record).call
    get shipment_returns_path
    row = inertia_props.fetch("shipment_returns").find { |entry| entry["id"] == record.id }
    expect(row.fetch("restocked_at")).to be_present
    expect(row).to include("restockable" => false, "cancellable" => false)
  end

  it "rejects a second restock without changing stocks" do
    box = shipped_box(order_number: "ORD-RET-212")
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    Shipping::ReturnRestocker.new(record).call

    post restock_shipment_return_path(record)

    expect(response).to redirect_to(shipment_returns_path)
    expect(stocks(:a_001).reload.quantity).to eq(10)
    expect(stocks(:a_002).reload.quantity).to eq(20)
  end

  it "rejects cancelling a restocked return" do
    box = shipped_box(order_number: "ORD-RET-213")
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    Shipping::ReturnRestocker.new(record).call

    expect {
      delete shipment_return_path(record)
    }.not_to change { ShipmentReturn.count }
    expect(response).to redirect_to(shipment_returns_path)
    expect(box.reload.status).to eq("returned")
    expect(stocks(:a_001).reload.quantity).to eq(10)
    expect(stocks(:a_002).reload.quantity).to eq(20)
  end

  it "shipments index flags returned boxes" do
    box = shipped_box(order_number: "ORD-RET-209")
    get shipments_path
    row = inertia_props.fetch("shipped").find { |entry| entry["id"] == box.id }
    expect(row.fetch("returned")).to be(false)

    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    get shipments_path
    row = inertia_props.fetch("shipped").find { |entry| entry["id"] == box.id }
    expect(row.fetch("returned")).to be(true)
  end
end
