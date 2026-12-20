# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shipping::TruckDispatch do
  def shipped_box(number:, address: "東京都千代田区1-1-1",
                  recipient_latitude: nil, recipient_longitude: nil)
    order = create_packed_order(
      order_number: number, product: products(:one), quantity: 1, inspect: true,
      warehouse: warehouses(:main), recipient_name: "配車テスト", recipient_address: address,
      recipient_latitude:, recipient_longitude:
    )
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.reload
  end

  def truck(capacity:, status: "active", warehouse: warehouses(:main))
    Truck.create!(
      vehicle_number: "DISPATCH-#{SecureRandom.hex(3)}",
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: capacity,
      warehouse: warehouse,
      status: status,
      inspection_due_on: Date.current + 1.year
    )
  end

  it "groups nearby shipments and never proposes more than a truck can carry" do
    first = shipped_box(number: "ORD-DISPATCH-001")
    second = shipped_box(number: "ORD-DISPATCH-002")
    vehicle = truck(capacity: 200)

    proposal = described_class::Proposal.call

    expect(proposal[:trucks].find { |entry| entry[:id] == vehicle.id }[:load]).to be <= vehicle.capacity
    assigned_stops = proposal[:stops].select { |stop| stop[:truck_id] == vehicle.id }
    expect(assigned_stops.size).to eq(1)
    expect(assigned_stops.first[:boxes].size).to eq(2)
    expect(assigned_stops.first[:visit_order]).to eq(1)
    expect(assigned_stops.sum { |stop| stop[:load] }).to be <= vehicle.capacity
    expect(proposal[:stops].flat_map { |stop| stop[:boxes].map { |box| box[:id] } })
      .to contain_exactly(first.id, second.id)
  end

  it "rejects over-capacity confirmation and records a valid truck and visit order" do
    first = shipped_box(number: "ORD-DISPATCH-003")
    second = shipped_box(number: "ORD-DISPATCH-004", address: "東京都千代田区1-2-1")
    vehicle = truck(capacity: 100)
    assignments = [ first, second ].each_with_index.map do |box, index|
      { box_id: box.id, truck_id: vehicle.id, visit_order: index + 1 }
    end

    expect {
      described_class::Confirm.call(delivery_date: first.order.delivery_date, assignments:)
    }.to raise_error(described_class::Confirm::InvalidAssignment, "トラックの積載量を超えています")
    expect(first.reload.truck_id).to be_nil
    expect(second.reload.truck_id).to be_nil

    result = described_class::Confirm.call(
      delivery_date: first.order.delivery_date,
      assignments: assignments.first(1)
    )

    expect(result).to eq(1)
    expect(first.reload).to have_attributes(truck_id: vehicle.id, visit_order: 1)
    expect(second.reload.truck_id).to be_nil
  end

  it "keeps every shipped box of one order on the same truck and predicts two-hour windows" do
    regular = create_stocked_product(
      code: "DISPATCH-REGULAR-#{SecureRandom.hex(2)}", quantity: 5,
      warehouse: warehouses(:main), shelf: shelves(:a001_001), packaging_size: 100
    )
    cool = create_stocked_product(
      code: "DISPATCH-COOL-#{SecureRandom.hex(2)}", quantity: 5,
      warehouse: warehouses(:main), shelf: shelves(:a001_001), packaging_size: 100, cool: true
    )
    order = create_order_with_lines(
      order_number: "ORD-DISPATCH-MULTI-#{SecureRandom.hex(2)}",
      lines: [ [ regular[:product], 1 ], [ cool[:product], 1 ] ]
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current)
    boxes = order.shipment_boxes.to_a
    expect(boxes.size).to eq(2)
    boxes.each { |box| Shipping::BoxShipper.new(box).call }

    first_truck = truck(capacity: 200)
    second_truck = truck(capacity: 200)
    split_assignments = boxes.each_with_index.map do |box, index|
      { box_id: box.id, truck_id: [ first_truck, second_truck ][index].id, visit_order: 1 }
    end
    expect {
      described_class::Confirm.call(delivery_date: order.delivery_date, assignments: split_assignments)
    }.to raise_error(
      described_class::Confirm::InvalidAssignment,
      "同じ注文の箱は同じトラック・訪問順に割り当ててください"
    )
    expect(boxes.map { |box| box.reload.truck_id }).to all(be_nil)
    expect(
      described_class::Confirm.call(
        delivery_date: order.delivery_date,
        assignments: [ { box_id: boxes.first.id, truck_id: first_truck.id, visit_order: 4 } ]
      )
    ).to eq(1)
    proposal = described_class::Proposal.call(delivery_date: order.delivery_date)
    remaining_stop = proposal[:stops].find { |stop| stop[:boxes].any? { |box| box[:id] == boxes.last.id } }
    expect(remaining_stop).to include(truck_id: first_truck.id, visit_order: 4)
    expect(
      described_class::Confirm.call(
        delivery_date: order.delivery_date,
        assignments: [ { box_id: boxes.last.id, truck_id: first_truck.id, visit_order: 4 } ]
      )
    ).to eq(1)
    expect(boxes.map { |box| box.reload.truck_id }).to all(eq(first_truck.id))

    first = shipped_box(number: "ORD-DISPATCH-ETA-001")
    second = shipped_box(number: "ORD-DISPATCH-ETA-002", address: "東京都台東区1-2-1")
    route_truck = truck(capacity: 200)
    date = first.order.delivery_date
    second.order.update!(delivery_date: date)
    assignments = [
      { box_id: first.id, truck_id: route_truck.id, visit_order: 1 },
      { box_id: second.id, truck_id: route_truck.id, visit_order: 2 }
    ]

    expect {
      described_class::Confirm.call(delivery_date: date, assignments:)
    }.to change { first.order.reload.arrival_window_start_at }.from(nil)
    expect(first.order.reload).to have_attributes(
      arrival_window_start_at: Time.zone.local(date.year, date.month, date.day, 8),
      arrival_window_end_at: Time.zone.local(date.year, date.month, date.day, 10)
    )
    expect(second.order.reload).to have_attributes(
      arrival_window_start_at: Time.zone.local(date.year, date.month, date.day, 10),
      arrival_window_end_at: Time.zone.local(date.year, date.month, date.day, 12)
    )

    second.order.update!(arrival_window_start_at: nil, arrival_window_end_at: nil)
    expect {
      Shipping::TruckDispatch::ArrivalWindowCalculator.call(delivery_date: date)
    }.to change { second.order.reload.arrival_window_start_at }.from(nil)
  end

  it "uses delivery coordinates and an adjusted departure time for arrival predictions" do
    first = shipped_box(
      number: "ORD-DISPATCH-COORD-001",
      recipient_latitude: 35.0, recipient_longitude: 139.0
    )
    second = shipped_box(
      number: "ORD-DISPATCH-COORD-002",
      recipient_latitude: 36.0, recipient_longitude: 139.0
    )
    vehicle = truck(capacity: 200)

    described_class::Confirm.call(
      delivery_date: first.order.delivery_date,
      departure_time: "09:20",
      assignments: [
        { box_id: first.id, truck_id: vehicle.id, visit_order: 1 },
        { box_id: second.id, truck_id: vehicle.id, visit_order: 2 }
      ]
    )

    expect(first.order.reload).to have_attributes(
      arrival_window_start_at: Time.zone.local(first.order.delivery_date.year,
                                                first.order.delivery_date.month,
                                                first.order.delivery_date.day, 10),
      arrival_window_end_at: Time.zone.local(first.order.delivery_date.year,
                                              first.order.delivery_date.month,
                                              first.order.delivery_date.day, 12)
    )
    expect(second.order.reload).to have_attributes(
      arrival_window_start_at: Time.zone.local(second.order.delivery_date.year,
                                                second.order.delivery_date.month,
                                                second.order.delivery_date.day, 14),
      arrival_window_end_at: Time.zone.local(second.order.delivery_date.year,
                                              second.order.delivery_date.month,
                                              second.order.delivery_date.day, 16)
    )
  end

  it "does not propose maintenance or out-of-warehouse trucks" do
    box = shipped_box(number: "ORD-DISPATCH-005")
    truck(capacity: 100, status: "maintenance")
    truck(capacity: 100, warehouse: warehouses(:sub))

    proposal = described_class::Proposal.call

    expect(proposal[:stops].find { |stop| stop[:boxes].any? { |entry| entry[:id] == box.id } }[:truck_id])
      .to be_nil
  end

  it "keeps the selected date available after every shipped box is assigned" do
    box = shipped_box(number: "ORD-DISPATCH-006")
    vehicle = truck(capacity: 100)
    date = box.order.delivery_date

    described_class::Confirm.call(
      delivery_date: date,
      assignments: [ { box_id: box.id, truck_id: vehicle.id, visit_order: 1 } ]
    )

    proposal = described_class::Proposal.call(delivery_date: date)

    expect(proposal[:delivery_date]).to eq(date.iso8601)
    expect(proposal[:available_dates]).to include(date.iso8601)
    expect(proposal[:stops]).to be_empty
  end

  it "starts proposed visits after the truck's last confirmed visit" do
    existing_box = shipped_box(number: "ORD-DISPATCH-007")
    vehicle = truck(capacity: 200)
    date = existing_box.order.delivery_date
    described_class::Confirm.call(
      delivery_date: date,
      assignments: [ { box_id: existing_box.id, truck_id: vehicle.id, visit_order: 4 } ]
    )
    next_box = shipped_box(number: "ORD-DISPATCH-008", address: "東京都千代田区1-2-1")
    next_box.order.update!(delivery_date: date)

    proposal = described_class::Proposal.call(delivery_date: date)

    expect(proposal[:trucks].find { |entry| entry[:id] == vehicle.id }[:last_visit_order]).to eq(4)
    expect(proposal[:stops].find { |stop| stop[:boxes].any? { |box| box[:id] == next_box.id } })
      .to include(truck_id: vehicle.id, visit_order: 5)
  end
end
