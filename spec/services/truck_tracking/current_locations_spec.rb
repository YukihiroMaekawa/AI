# frozen_string_literal: true

require "rails_helper"

RSpec.describe TruckTracking::CurrentLocations do
  let(:redis) { instance_double(Redis) }
  let(:service) { described_class.new(redis: redis, key_prefix: "test_location") }

  it "reads and validates current coordinates from the truck Redis key" do
    allow(redis).to receive(:get).with("test_location:42").and_return(
      { latitude: 35.68, longitude: 139.76, recorded_at: "2026-12-19T08:30:00Z" }.to_json
    )

    expect(service.call(truck_ids: [ 42 ])).to eq(
      42 => {
        latitude: 35.68,
        longitude: 139.76,
        recorded_at: Time.zone.parse("2026-12-19T08:30:00Z").iso8601
      }
    )
  end

  it "returns no location for invalid data or an unavailable Redis" do
    allow(redis).to receive(:get).with("test_location:1")
      .and_return({ latitude: 91, longitude: 0, recorded_at: Time.current.iso8601 }.to_json)
    allow(redis).to receive(:get).with("test_location:2").and_raise(Redis::CannotConnectError, "offline")
    allow(redis).to receive(:get).with("test_location:3").and_return("{invalid")

    expect(service.call(truck_ids: [ 1, 2, 3 ])).to eq(1 => nil, 2 => nil, 3 => nil)
  end

  it "does not connect to Redis in E2E mock mode" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("TRACK_LOCATION_MOCK").and_return("1")
    expect(redis).not_to receive(:get)

    expect(service.call(truck_ids: [ 42 ])).to eq({})
  end
end
