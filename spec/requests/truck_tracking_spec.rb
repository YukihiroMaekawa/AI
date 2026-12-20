# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Truck tracking", type: :request do
  def create_truck(vehicle_number, terminal: true)
    truck = Truck.create!(
      vehicle_number: vehicle_number,
      registration_number: "品川 500 あ 9876",
      vehicle_type: "2t",
      capacity: 2000,
      warehouse: warehouses(:main),
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
    VehicleTerminal.create!(terminal_code: "TERM-#{vehicle_number}", truck: truck,
                            password: "123456") if terminal
    truck
  end

  def log_in_driver(truck, driver_code:, stopped:)
    terminal = truck.vehicle_terminals.first
    driver = Driver.create!(driver_code: driver_code, name: "#{driver_code} 運転手")
    session, = DriverSession.issue!(vehicle_terminal: terminal, driver: driver)
    session.update!(stopped: stopped)
  end

  before do
    allow(TruckTracking::CurrentLocations).to receive(:call).and_return({})
  end

  it "shows the driver, warehouse, last position, and server-classified session states" do
    running = create_truck("RUN-001")
    stopped = create_truck("STOP-001")
    logged_out = create_truck("OUT-001")
    log_in_driver(running, driver_code: "RUN-D", stopped: false)
    log_in_driver(stopped, driver_code: "STOP-D", stopped: true)
    allow(TruckTracking::CurrentLocations).to receive(:call).and_return(
      running.id => {
        latitude: 35.68,
        longitude: 139.76,
        recorded_at: "2026-12-19T08:30:00Z"
      }
    )

    get truck_tracking_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("truck_tracking/index")
    trucks = inertia_props.fetch("trucks").index_by { |truck| truck.fetch("vehicle_number") }
    expect(trucks.fetch("RUN-001")).to include(
      "driver_name" => "RUN-D 運転手",
      "warehouse_label" => warehouses(:main).label,
      "status" => "運行中",
      "status_color" => "green",
      "latitude" => 35.68,
      "last_updated_at" => "2026-12-19T08:30:00Z"
    )
    expect(trucks.fetch("STOP-001")).to include("status" => "停止中", "status_color" => "yellow")
    expect(trucks.fetch("OUT-001")).to include("status" => "未ログイン", "status_color" => "gray")
    expect(AuditLog.where(feature: "truck_tracking", action: "index").last.result).to eq("success")
  end

  it "queries route history for the selected truck and requested date range" do
    truck = create_truck("HIST-001")
    history_client = instance_double(TruckTracking::History, enabled?: true, call: [])
    allow(TruckTracking::History).to receive(:new).and_return(history_client)
    from = Time.zone.parse("2026-12-19T08:00")
    to = Time.zone.parse("2026-12-19T10:00")

    get truck_tracking_path, params: {
      truck_id: truck.id,
      from: "2026-12-19T08:00",
      to: "2026-12-19T10:00"
    }

    expect(response).to have_http_status(:success)
    expect(history_client).to have_received(:call).with(truck_id: truck.id, from: from, to: to)
    expect(inertia_props.fetch("selected_truck_id")).to eq(truck.id)
  end

  it "does not query an invalid time range" do
    truck = create_truck("INVALID-001")
    history_client = instance_double(TruckTracking::History, enabled?: true, call: [])
    allow(TruckTracking::History).to receive(:new).and_return(history_client)

    get truck_tracking_path, params: {
      truck_id: truck.id,
      from: "2026-12-19T10:00",
      to: "2026-12-19T08:00"
    }

    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("history_error")).to include("開始日時は終了日時より前")
    expect(history_client).not_to have_received(:call)
  end

  it "requires the operational management read permission" do
    sign_in_as(create_user_with_screens([]))

    get truck_tracking_path

    expect(response).to have_http_status(:forbidden)
  end
end
