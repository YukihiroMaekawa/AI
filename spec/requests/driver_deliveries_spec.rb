# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Driver deliveries", type: :request do
  def create_truck(vehicle_number)
    Truck.create!(
      vehicle_number: vehicle_number,
      registration_number: "品川 500 あ 9876",
      vehicle_type: "2t",
      capacity: 100_000,
      warehouse: warehouses(:main),
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
  end

  def create_assigned_box(truck:, order_number:, visit_order:, address:, delivery_date: Date.current,
    delivery_time_slot: nil, recipient_latitude: nil, recipient_longitude: nil)
    box = create_shipped_box(
      order_number: order_number,
      address: address,
      delivery_date: delivery_date,
      delivery_time_slot: delivery_time_slot,
      recipient_latitude: recipient_latitude,
      recipient_longitude: recipient_longitude
    )
    assign_boxes(truck, [ box ], visit_order:, delivery_date:)
    box.reload
  end

  def create_shipped_box(order_number:, address:, delivery_date:, delivery_time_slot: nil,
    recipient_latitude: nil, recipient_longitude: nil)
    order = create_packed_order(
      order_number: order_number,
      product: products(:one),
      quantity: 1,
      inspect: true,
      warehouse: warehouses(:main),
      recipient_name: order_number,
      recipient_address: address,
      delivery_date: delivery_date,
      delivery_time_slot: delivery_time_slot,
      recipient_latitude: recipient_latitude,
      recipient_longitude: recipient_longitude
    )
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.reload
  end

  def assign_boxes(truck, boxes, visit_order:, delivery_date:)
    Shipping::TruckDispatch::Confirm.call(
      delivery_date: delivery_date,
      assignments: boxes.map do |box|
        { box_id: box.id, truck_id: truck.id, visit_order: visit_order }
      end
    )
  end

  def session_headers(truck)
    terminal = VehicleTerminal.create!(
      terminal_code: "TERM-#{truck.vehicle_number}",
      truck: truck,
      password: "123456"
    )
    driver = Driver.create!(driver_code: "DR-#{truck.vehicle_number}", name: "運転 花子")
    _, token = DriverSession.issue!(vehicle_terminal: terminal, driver: driver)
    { "Authorization" => "Bearer " + token }
  end

  it "returns only this truck's deliveries for today in fixed visit order" do
    truck = create_truck("DRIVER-001")
    other_truck = create_truck("DRIVER-002")
    headers = session_headers(truck)
    first_box = create_shipped_box(
      order_number: "ORD-DRIVER-001",
      address: "東京都千代田区9-9-9",
      delivery_date: Date.current,
      delivery_time_slot: "morning",
      recipient_latitude: 35.681236,
      recipient_longitude: 139.767125
    )
    second_box = create_shipped_box(
      order_number: "ORD-DRIVER-002",
      address: "東京都千代田区9-9-9",
      delivery_date: Date.current,
      recipient_latitude: 35.681236,
      recipient_longitude: 139.767125
    )
    assign_boxes(truck, [ first_box, second_box ], visit_order: 2, delivery_date: Date.current)
    later_box = create_assigned_box(
      truck: truck, order_number: "ORD-DRIVER-003", visit_order: 5,
      address: "東京都千代田区1-1-1"
    )
    create_assigned_box(
      truck: other_truck, order_number: "ORD-DRIVER-004", visit_order: 1,
      address: "東京都千代田区0-0-0"
    )
    create_assigned_box(
      truck: truck, order_number: "ORD-DRIVER-005", visit_order: 6,
      address: "東京都千代田区2-2-2", delivery_date: Date.current + 1
    )

    get "/api/v1/driver_session/deliveries", headers: headers

    expect(response).to have_http_status(:success)
    expect(response.headers["Cache-Control"]).to eq("no-store")
    deliveries = response_json.fetch("deliveries")
    expect(deliveries.map { |delivery| delivery.fetch("visit_order") }).to eq([ 2, 5 ])
    expect(deliveries.first).to include(
      "recipient_name" => first_box.order.recipient_name,
      "address" => first_box.order.recipient_address,
      "box_count" => 2,
      "delivery_time" => "午前中 / 指定なし",
      "latitude" => 35.681236,
      "longitude" => 139.767125,
      "completed" => false
    )
    expect(deliveries.last.fetch("recipient_name")).to eq(later_box.order.recipient_name)
    expect(AuditLog.where(feature: "driver_deliveries", action: "index").last.result).to eq("success")
    expect(second_box.reload.delivered_at).to be_nil
  end

  it "marks every box at an assigned stop completed for this truck" do
    truck = create_truck("DRIVER-003")
    headers = session_headers(truck)
    boxes = 2.times.map do |index|
      create_shipped_box(
        order_number: "ORD-DRIVER-COMPLETE-#{index}",
        address: "東京都千代田区3-3-3",
        delivery_date: Date.current
      )
    end
    assign_boxes(truck, boxes, visit_order: 3, delivery_date: Date.current)

    patch "/api/v1/driver_session/deliveries/3/complete", headers: headers

    expect(response).to have_http_status(:success)
    expect(response_json.fetch("deliveries").sole).to include(
      "visit_order" => 3,
      "box_count" => 2,
      "completed" => true
    )
    expect(boxes.map { |box| box.reload.delivered_at }).to all(be_present)
    expect(AuditLog.where(feature: "driver_deliveries", action: "complete").last.result)
      .to eq("success")
  end

  it "includes delivery preferences from every order in a consolidated box" do
    truck = create_truck("DRIVER-007")
    headers = session_headers(truck)
    orders = [
      create_allocated_order(
        order_number: "ORD-DRIVER-CONSOLIDATED-1",
        product: products(:one),
        quantity: 1,
        warehouse: warehouses(:main),
        recipient_name: "まとめ配送 花子",
        recipient_address: "東京都千代田区7-7-7",
        delivery_date: Date.current,
        delivery_time_slot: "morning"
      ),
      create_allocated_order(
        order_number: "ORD-DRIVER-CONSOLIDATED-2",
        product: products(:one),
        quantity: 1,
        warehouse: warehouses(:main),
        recipient_name: "まとめ配送 花子",
        recipient_address: "東京都千代田区7-7-7",
        delivery_date: Date.current,
        delivery_time_slot: "14_16"
      )
    ]
    Shipping::BoxPacker.new(orders).call
    box = orders.first.reload.shipment_boxes.first
    orders.each { |order| order.allocations.update_all(inspected_at: Time.current) }
    Shipping::BoxShipper.new(box).call
    assign_boxes(truck, [ box ], visit_order: 1, delivery_date: Date.current)

    get "/api/v1/driver_session/deliveries", headers: headers

    expect(response).to have_http_status(:success)
    expect(response_json.fetch("deliveries").sole.fetch("delivery_time"))
      .to eq("午前中 / 14時〜16時")
  end

  it "does not allow a later stop to be completed first" do
    truck = create_truck("DRIVER-006")
    headers = session_headers(truck)
    first_box = create_assigned_box(
      truck: truck, order_number: "ORD-DRIVER-FIRST", visit_order: 1,
      address: "東京都千代田区5-5-5"
    )
    later_box = create_assigned_box(
      truck: truck, order_number: "ORD-DRIVER-LATER", visit_order: 2,
      address: "東京都千代田区6-6-6"
    )

    patch "/api/v1/driver_session/deliveries/2/complete", headers: headers

    expect(response).to have_http_status(:not_found)
    expect(first_box.reload.delivered_at).to be_nil
    expect(later_box.reload.delivered_at).to be_nil
  end

  it "requires a valid driver session and hides other trucks' visits" do
    truck = create_truck("DRIVER-004")
    other_truck = create_truck("DRIVER-005")
    create_assigned_box(
      truck: other_truck, order_number: "ORD-DRIVER-OTHER", visit_order: 1,
      address: "東京都千代田区4-4-4"
    )

    get "/api/v1/driver_session/deliveries"
    expect(response).to have_http_status(:unauthorized)

    headers = session_headers(truck)
    get "/api/v1/driver_session/deliveries", headers: headers
    expect(response).to have_http_status(:success)
    expect(response_json.fetch("deliveries")).to be_empty

    patch "/api/v1/driver_session/deliveries/1/complete", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  private

  def response_json
    JSON.parse(response.body)
  end
end
