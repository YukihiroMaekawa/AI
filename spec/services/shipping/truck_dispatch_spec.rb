# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shipping::TruckDispatch do
  def shipped_box(number:, address: "東京都千代田区1-1-1")
    order = create_packed_order(
      order_number: number, product: products(:one), quantity: 1, inspect: true,
      warehouse: warehouses(:main), recipient_name: "配車テスト", recipient_address: address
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
