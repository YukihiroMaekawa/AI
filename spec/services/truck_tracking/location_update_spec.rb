# frozen_string_literal: true

require "rails_helper"

RSpec.describe TruckTracking::LocationUpdate do
  let(:truck) do
    Truck.create!(
      vehicle_number: "LOC-SVC-001", registration_number: "品川 500 あ 1113",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:redis) { instance_double(Redis) }
  let(:broadcaster) { class_double(TruckTracking::LocationBroadcaster, call: nil) }
  let(:service) do
    described_class.new(redis: redis, broadcaster: broadcaster, key_prefix: "test_location")
  end

  it "stores validated coordinates before broadcasting the truck update" do
    expect(redis).to receive(:set).with("test_location:#{truck.id}", String) do |_key, value|
      location = JSON.parse(value)
      expect(location).to include(
        "latitude" => 35.68,
        "longitude" => 139.76
      )
      expect(Time.zone.parse(location.fetch("recorded_at"))).to be_within(1.second).of(Time.current)
    end
    expect(broadcaster).to receive(:call).with(truck.id)

    service.call(truck: truck, latitude: "35.68", longitude: "139.76")
  end

  it "rejects coordinates outside valid latitude and longitude ranges" do
    expect(redis).not_to receive(:set)
    expect(broadcaster).not_to receive(:call)

    expect {
      service.call(truck: truck, latitude: 91, longitude: 139.76)
    }.to raise_error(ArgumentError)
  end

  it "broadcasts a server-classified dashboard snapshot to tracking subscribers" do
    snapshot = { id: truck.id, status: "運行中", status_color: "green" }
    allow(TruckTracking::Dashboard).to receive(:call).and_return([ snapshot ])
    expect(ActionCable.server).to receive(:broadcast).with(
      TruckTrackingChannel::STREAM, { truck: snapshot }
    )

    TruckTracking::LocationBroadcaster.call(truck.id)
  end
end
