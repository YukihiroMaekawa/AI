# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Vehicle terminals and drivers", type: :request do
  let(:truck) do
    Truck.create!(
      vehicle_number: "CRUD-001", registration_number: "品川 500 あ 1112",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end

  it "creates a vehicle terminal with a password digest and supports CRUD pages" do
    params = { terminal_code: "TERM-CRUD", truck_id: truck.id, password: "654321" }
    expect { post vehicle_terminals_path, params: { vehicle_terminal: params } }
      .to change(VehicleTerminal, :count).by(1)
    terminal = VehicleTerminal.find_by!(terminal_code: "TERM-CRUD")
    expect(terminal.password_digest).to start_with("$2a$")
    expect(terminal.password_digest).not_to include("654321")
    expect(AuditLog.where(subject_type: "VehicleTerminal").last.field_changes.keys)
      .not_to include("password_digest")

    get vehicle_terminals_path
    expect(inertia_component).to eq("vehicle_terminals/index")
    expect(inertia_props.fetch("vehicle_terminals").first)
      .to include("terminal_code" => "TERM-CRUD", "truck_label" => truck.label)

    get new_vehicle_terminal_path
    expect(inertia_component).to eq("vehicle_terminals/new")
    get edit_vehicle_terminal_path(terminal)
    expect(inertia_props.fetch("vehicle_terminal")).not_to have_key("password_digest")

    patch vehicle_terminal_path(terminal),
          params: { vehicle_terminal: { terminal_code: "CHANGED", truck_id: truck.id, password: "" } }
    expect(terminal.reload.terminal_code).to eq("TERM-CRUD")
    expect(terminal.authenticate("654321")).to be_truthy
    expect { delete vehicle_terminal_path(terminal) }.to change(VehicleTerminal, :count).by(-1)
  end

  it "accepts a password from the flat JSON form payload" do
    params = { terminal_code: "TERM-FLAT", truck_id: truck.id, password: "123456" }

    expect { post vehicle_terminals_path, params: params, as: :json }
      .to change(VehicleTerminal, :count).by(1)
    expect(VehicleTerminal.find_by!(terminal_code: "TERM-FLAT").authenticate("123456")).to be_truthy
  end

  it "creates and manages drivers with unique arbitrary IDs" do
    params = { driver_code: "a/id-任意", name: "運転 太郎", phone: "090-1234-5678" }
    expect { post drivers_path, params: { driver: params } }.to change(Driver, :count).by(1)
    driver = Driver.find_by!(driver_code: "a/id-任意")

    get drivers_path
    expect(inertia_component).to eq("drivers/index")
    expect(inertia_props.fetch("drivers").first)
      .to include("driver_code" => "a/id-任意", "name" => "運転 太郎")

    get new_driver_path
    expect(inertia_component).to eq("drivers/new")
    get edit_driver_path(driver)
    expect(inertia_props.fetch("driver")).to include("id" => driver.id)

    expect { post drivers_path, params: { driver: params } }.not_to change(Driver, :count)
    patch driver_path(driver), params: { driver: params.merge(name: "運転 次郎") }
    expect(driver.reload.name).to eq("運転 次郎")
    expect { delete driver_path(driver) }.to change(Driver, :count).by(-1)
  end

  it "requires a six digit terminal password" do
    expect {
      post vehicle_terminals_path,
           params: { vehicle_terminal: { terminal_code: "BAD", truck_id: truck.id, password: "12345" } }
    }.not_to change(VehicleTerminal, :count)
  end
end
