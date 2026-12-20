# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Shipments" do
  def packed_order(inspect: true, quantity: 25)
    create_packed_order(
      order_number: "ORD-SHIP-001", product: products(:one), quantity: quantity, inspect: inspect,
      recipient_name: "出庫太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "shipping a box decrements stocks and marks the order shipped when all boxes are out" do
    order = packed_order
    box = order.shipment_boxes.first
    stock1 = stocks(:a_001) # 10
    stock2 = stocks(:a_002) # 20

    post ship_shipment_box_path(box)
    expect(response).to redirect_to(shipments_path)

    expect(order.reload.status).to eq("shipped")
    expect(box.reload.status).to eq("shipped")
    expect(stock1.reload.allocated_quantity).to eq(0)
    expect(stock2.reload.allocated_quantity).to eq(0)
    expect(stock1.reload.quantity).to eq(0)
    expect(stock2.reload.quantity).to eq(5)
  end

  it "shipping is blocked until inspection is complete" do
    order = packed_order(inspect: false)
    box = order.shipment_boxes.first
    expect {
      post ship_shipment_box_path(box)
    }.not_to change { stocks(:a_001).reload.quantity }
    expect(order.reload.status).to eq("packed")
    expect(order.allocations.exists?).to be_truthy
  end

  it "shipper raises when stock was reduced after allocation" do
    order = packed_order
    box = order.shipment_boxes.first
    # 画面からは引当済み未満に下げられないため、不整合データの再現に update_columns を使う
    stocks(:a_001).update_columns(quantity: 3)
    expect { Shipping::BoxShipper.new(box).call }.to raise_error(Shipping::BoxShipper::InsufficientStock)
    expect(order.reload.status).to eq("packed")
  end

  it "shipments index lists waiting boxes and the confirm page shows stock before and after" do
    order = packed_order
    box = order.shipment_boxes.first
    get shipments_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"shipments/index"')
    expect(response.body).to include("ORD-SHIP-001")
    expect(response.body).to include(box.slip_number)

    get shipment_shipment_box_path(box)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"orders/shipment"')
  end

  it "shipment page is not available for a shipped box" do
    order = packed_order
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    get shipment_shipment_box_path(box)
    expect(response).to redirect_to(shipments_path)
    follow_redirect!
    expect(response.body).to include("この箱は出庫済みです")
  end

  it "bulk ship enqueues a batch run and redirects to its page" do
    order = packed_order
    box = order.shipment_boxes.first
    batch = nil
    expect {
      post bulk_ship_shipments_path, params: { box_ids: [ box.id ] }
      batch = BatchRun.last
    }.to change { BatchRun.count }.by(1)
    expect(response).to redirect_to(batch_run_path(batch))
    expect(batch.kind).to eq("bulk_shipping")
    expect(batch.total_count).to be_nil
    expect(batch.input["box_ids"]).to eq([ box.id ])
    # ワーカー未実行の間はまだ出庫されない
    expect(box.reload.status).to eq("packed")
  end

  it "shipments index gives a tracking url only to shipped boxes" do
    order = packed_order
    box = order.shipment_boxes.first

    get shipments_path
    row = inertia_props.fetch("waiting").find { |entry| entry["id"] == box.id }
    expect(row.fetch("tracking_url")).to be_nil

    Shipping::BoxShipper.new(box).call
    get shipments_path
    row = inertia_props.fetch("shipped").find { |entry| entry["id"] == box.id }
    expect(row.fetch("tracking_url")).to eq(
      "https://jizen.kuronekoyamato.co.jp/jizen/servlet/crjz.b.NQ0010?id=#{box.slip_number}"
    )
  end

  # 一括出庫のチェックボックス表示はこの ready フラグで決まる。
  # 未検品の箱が選べないことは E2E ではなくここで担保する
  it "shipments index marks a box ready only after inspection is complete" do
    order = packed_order(inspect: false)
    box = order.shipment_boxes.first

    get shipments_path
    row = inertia_props.fetch("waiting").find { |entry| entry["id"] == box.id }
    expect(row.fetch("ready")).to be(false)

    box.allocations.each { |allocation| allocation.update!(inspected_at: Time.current) }
    get shipments_path
    row = inertia_props.fetch("waiting").find { |entry| entry["id"] == box.id }
    expect(row.fetch("ready")).to be(true)
  end

  it "shipments index builds the tracking url for the order's carrier" do
    order = create_packed_order(
      order_number: "ORD-SHIP-002", product: products(:one), quantity: 25, inspect: true,
      recipient_name: "出庫花子", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 20), status: "pending", carrier: "sagawa"
    )
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call

    get shipments_path
    row = inertia_props.fetch("shipped").find { |entry| entry["id"] == box.id }
    expect(row.fetch("tracking_url")).to eq(
      "https://k2k.sagawa-exp.co.jp/p/web/okurijosearch.do?okurijoNo=#{box.slip_number}"
    )
  end

  it "proposes and confirms a capacity-safe truck assignment" do
    order = packed_order(quantity: 1)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    truck = Truck.create!(
      vehicle_number: "TR-DISPATCH-001",
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: 100,
      warehouse: order.warehouse,
      status: "active",
      inspection_due_on: Date.current + 1.year
    )

    get truck_dispatches_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("truck_dispatches/index")
    proposal = inertia_props.fetch("stops").find { |stop| stop["boxes"].any? { |entry| entry["id"] == box.id } }
    expect(proposal).to include("truck_id" => truck.id, "visit_order" => 1)

    post confirm_truck_dispatches_path,
         params: { delivery_date: order.delivery_date,
                   assignments: [ { box_id: box.id, truck_id: truck.id, visit_order: 1 } ] }

    expect(response).to redirect_to(truck_dispatches_path(delivery_date: order.delivery_date))
    expect(box.reload).to have_attributes(truck_id: truck.id, visit_order: 1)
    expect(order.reload.arrival_window_start_at).to be_present
    expect(order.arrival_window_end_at - order.arrival_window_start_at).to eq(2.hours)
    expect(AuditLog.where(feature: "shipments", subject_type: "ShipmentBox", subject_id: box.id))
      .to be_present
  end

  it "recalculates arrival windows for a delivery date" do
    order = packed_order(quantity: 1)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    truck = Truck.create!(
      vehicle_number: "TR-DISPATCH-RECALC-001",
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: 100,
      warehouse: order.warehouse,
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
    Shipping::TruckDispatch::Confirm.call(
      delivery_date: order.delivery_date,
      assignments: [ { box_id: box.id, truck_id: truck.id, visit_order: 1 } ]
    )
    order.update!(arrival_window_start_at: nil, arrival_window_end_at: nil)

    post recalculate_truck_dispatches_path,
         params: { delivery_date: order.delivery_date, departure_time: "11:00" }

    expect(response).to redirect_to(truck_dispatches_path(delivery_date: order.delivery_date))
    expect(order.reload.arrival_window_start_at)
      .to eq(Time.zone.local(order.delivery_date.year, order.delivery_date.month, order.delivery_date.day, 10))
    expect(order.arrival_window_end_at - order.arrival_window_start_at).to eq(2.hours)
  end

  it "maps truck dispatch requests to shipment permissions and audit features" do
    expect(ScreenCatalog.screen_key_for_controller("truck_dispatches")).to eq("shipments")
    expect(ScreenCatalog.operation_for("truck_dispatches", "index")).to eq("read")
    expect(ScreenCatalog.operation_for("truck_dispatches", "confirm")).to eq("update")
    expect(ScreenCatalog.operation_for("truck_dispatches", "recalculate")).to eq("update")
    expect(AuditLogging.feature_for_controller("truck_dispatches")).to eq("shipments")
  end
end
