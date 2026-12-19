# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Driver locations", type: :request do
  let(:truck) do
    Truck.create!(
      vehicle_number: "LOC-001", registration_number: "品川 500 あ 1112",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "LOC-TERM", truck: truck, password: "123456")
  end
  let(:driver) { Driver.create!(driver_code: "LOC-DRIVER", name: "運転 花子") }
  let(:session_token) { DriverSession.issue!(vehicle_terminal: terminal, driver: driver).last }

  it "updates the authenticated driver's truck and records the action as successful" do
    expect(TruckTracking::LocationUpdate).to receive(:call).with(
      truck: truck, latitude: 35.68, longitude: 139.76
    )

    patch "/api/v1/driver_session/location",
          params: { latitude: 35.68, longitude: 139.76 },
          headers: { "Authorization" => [ "Bearer", session_token ].join(" ") },
          as: :json

    expect(response).to have_http_status(:no_content)
    expect(AuditLog.where(feature: "truck_tracking", action: "update").last.result)
      .to eq("success")
  end

  it "rejects an expired or missing driver session" do
    patch "/api/v1/driver_session/location",
          params: { latitude: 35.68, longitude: 139.76 },
          as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it "rejects invalid coordinates" do
    allow(TruckTracking::LocationUpdate).to receive(:call).and_raise(ArgumentError)

    patch "/api/v1/driver_session/location",
          params: { latitude: 91, longitude: 139.76 },
          headers: { "Authorization" => [ "Bearer", session_token ].join(" ") },
          as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end
end
