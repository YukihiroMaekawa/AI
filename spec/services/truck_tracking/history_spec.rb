# frozen_string_literal: true

require "rails_helper"

RSpec.describe TruckTracking::History do
  let(:client) { instance_double(Aws::DynamoDB::Client) }
  let(:from) { Time.zone.parse("2026-12-19T08:00:00Z") }
  let(:to) { Time.zone.parse("2026-12-19T10:00:00Z") }
  let(:service) do
    described_class.new(table: "truck_locations", region: "local", sdk_client: client)
  end
  let(:item) do
    {
      "latitude" => { "N" => "35.68" },
      "longitude" => { "N" => "139.76" },
      "recorded_at" => { "S" => "2026-12-19T09:00:00.000000Z" }
    }
  end

  it "queries the selected truck and inclusive time range from DynamoDB" do
    allow(client).to receive(:query).and_return(
      double(items: [ item ], last_evaluated_key: nil)
    )

    expect(service.call(truck_id: 42, from: from, to: to)).to eq(
      [
        {
          latitude: 35.68,
          longitude: 139.76,
          recorded_at: Time.zone.parse("2026-12-19T09:00:00Z").iso8601
        }
      ]
    )
    expect(client).to have_received(:query).with(hash_including(
      table_name: "truck_locations",
      expression_attribute_values: {
        ":truck_id" => { "S" => "42" },
        ":from" => { "S" => from.utc.iso8601(6) },
        ":to" => { "S" => to.utc.iso8601(6) }
      },
      scan_index_forward: true
    ))
  end

  it "follows DynamoDB pagination and skips invalid coordinates" do
    continuation = { "truck_id" => { "S" => "42" }, "recorded_at" => { "S" => "cursor" } }
    allow(client).to receive(:query).and_return(
      double(items: [ item.merge("latitude" => { "N" => "91" }),
                     item.merge("recorded_at" => { "S" => "2026-12-19T08:30:00Z" }) ],
             last_evaluated_key: continuation),
      double(items: [ item ], last_evaluated_key: nil)
    )

    expect(service.call(truck_id: 42, from: from, to: to).map { |point| point[:latitude] })
      .to eq([ 35.68, 35.68 ])
    expect(client).to have_received(:query).twice
  end

  it "does not connect to DynamoDB when the table is not configured" do
    service = described_class.new(table: nil, region: "local", sdk_client: client)
    allow(client).to receive(:query)

    expect(service.call(truck_id: 42, from: from, to: to)).to eq([])
    expect(client).not_to have_received(:query)
  end

  it "does not connect to DynamoDB in E2E mock mode" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("TRACK_LOCATION_MOCK").and_return("1")
    allow(client).to receive(:query)

    expect(service.call(truck_id: 42, from: from, to: to)).to eq([])
    expect(client).not_to have_received(:query)
  end
end
