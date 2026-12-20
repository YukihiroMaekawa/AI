# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customer delivery tracking", type: :request do
  before do
    allow(TruckTracking::CurrentLocations).to receive(:call).and_return({})
  end

  it "shows privacy-safe delivery details without login", :unauthenticated do
    order, box, truck = shipped_order
    allow(TruckTracking::CurrentLocations).to receive(:call).and_return(
      truck.id => { latitude: 35.68, longitude: 139.76, recorded_at: "2026-12-20T01:00:00Z" }
    )

    get customer_delivery_tracking_path, params: { order_number: order.order_number }

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("customer_delivery_tracking/show")
    tracking = inertia_props.fetch("tracking")
    expect(tracking).to include(
      "found" => true,
      "order_number" => order.order_number,
      "arrival_window" => order.arrival_window_label,
      "delivery_status" => "配送中",
      "locations" => [
        { "latitude" => 35.68, "longitude" => 139.76, "recorded_at" => "2026-12-20T01:00:00Z" }
      ]
    )
    expect(response.body).not_to include(order.recipient_name, order.recipient_address,
                                          order.recipient_phone)
    expect(box.reload).to be_shipped
    audit = AuditLog.where(feature: "customer_delivery_tracking", action: "show").last
    expect(audit).to have_attributes(result: "success", path: customer_delivery_tracking_path)
  end

  it "reports an unknown order number without returning customer information", :unauthenticated do
    get customer_delivery_tracking_path, params: { order_number: "ORD-NOT-FOUND" }

    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("tracking")).to eq("found" => false)
  end

  it "shows a not-yet-shipped order without querying truck locations", :unauthenticated do
    order = create_packed_order(
      order_number: "ORD-TRACK-PACKED",
      product: products(:one),
      quantity: 1
    )

    get customer_delivery_tracking_path, params: { order_number: order.order_number }

    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("tracking", "delivery_status")).to eq("未出庫")
    expect(TruckTracking::CurrentLocations).not_to have_received(:call)
  end

  it "keeps the page available when the current-location store is unavailable", :unauthenticated do
    order, = shipped_order
    allow(TruckTracking::CurrentLocations).to receive(:call).and_raise(Redis::BaseError, "offline")

    get customer_delivery_tracking_path, params: { order_number: order.order_number }

    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("tracking", "delivery_status")).to eq("配送中")
    expect(inertia_props.dig("tracking", "locations")).to eq([])
  end

  it "distinguishes a shipped box that has not been assigned to a truck", :unauthenticated do
    order, box, = shipped_order
    box.update!(truck: nil, visit_order: nil)

    get customer_delivery_tracking_path, params: { order_number: order.order_number }

    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("tracking", "delivery_status")).to eq("出庫済み")
    expect(TruckTracking::CurrentLocations).not_to have_received(:call)
  end

  it "shows delivery completion from server-side box state", :unauthenticated do
    order, box, = shipped_order
    box.update!(delivered_at: Time.current)

    get customer_delivery_tracking_path, params: { order_number: order.order_number }

    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("tracking", "delivery_status")).to eq("配達完了")
    expect(TruckTracking::CurrentLocations).not_to have_received(:call)
  end

  it "does not report completion while another box has not shipped", :unauthenticated do
    warehouse = warehouses(:main)
    normal_product = create_product(code: "TRACK-PARTIAL-NORMAL")
    cool_product = create_product(code: "TRACK-PARTIAL-COOL", cool: true)
    create_stocked_product(code: "TRACK-PARTIAL-NORMAL", quantity: 1,
                           warehouse: warehouse, product: normal_product)
    create_stocked_product(code: "TRACK-PARTIAL-COOL", quantity: 1,
                           warehouse: warehouse, product: cool_product)
    order = create_allocated_order_with_lines(
      order_number: "ORD-TRACK-PARTIAL",
      lines: [ [ normal_product, 1 ], [ cool_product, 1 ] ],
      warehouse: warehouse
    )
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    boxes = order.reload.shipment_boxes.to_a
    expect(boxes.size).to be > 1
    Shipping::BoxShipper.new(boxes.first).call
    boxes.first.update!(delivered_at: Time.current)

    get customer_delivery_tracking_path, params: { order_number: order.order_number }

    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("tracking", "delivery_status")).to eq("出庫済み")
  end

  it "requires the screen read permission for signed-in users" do
    sign_in_as(create_user_with_screens([]))

    get customer_delivery_tracking_path

    expect(response).to have_http_status(:forbidden)
  end

  def shipped_order
    start_at = Time.current.change(hour: 10, min: 0, sec: 0)
    order = create_packed_order(
      order_number: "ORD-TRACK-001",
      product: products(:one),
      quantity: 1,
      inspect: true,
      recipient_name: "非公開の宛名",
      recipient_address: "非公開の住所",
      recipient_phone: "090-1234-5678",
      arrival_window_start_at: start_at,
      arrival_window_end_at: start_at + 2.hours
    )
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    truck = Truck.create!(
      vehicle_number: "TRACK-001",
      registration_number: "品川 500 あ 9876",
      vehicle_type: "2t",
      capacity: 200,
      warehouse: order.warehouse,
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
    box.update!(truck:, visit_order: 1)

    [ order, box, truck ]
  end
end
