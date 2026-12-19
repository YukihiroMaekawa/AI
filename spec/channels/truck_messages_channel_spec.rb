# frozen_string_literal: true

require "rails_helper"

RSpec.describe TruckMessagesChannel, type: :channel do
  let(:truck) do
    Truck.create!(
      vehicle_number: "CABLE-001", registration_number: "品川 500 あ 1114",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "CABLE-TERM", truck: truck, password: "123456")
  end
  let(:driver) { Driver.create!(driver_code: "CABLE-DRIVER", name: "運転 花子") }

  it "streams only the terminal belonging to the authenticated driver session" do
    session = DriverSession.issue!(vehicle_terminal: terminal, driver: driver).first
    stub_connection driver_session: session

    subscribe vehicle_terminal_id: terminal.id

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("truck_messages:vehicle_terminal:#{terminal.id}")
  end

  it "rejects a driver session subscribing to another terminal" do
    session = DriverSession.issue!(vehicle_terminal: terminal, driver: driver).first
    stub_connection driver_session: session

    subscribe vehicle_terminal_id: terminal.id + 1

    expect(subscription).to be_rejected
  end
end
