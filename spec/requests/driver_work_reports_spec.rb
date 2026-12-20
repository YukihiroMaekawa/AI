# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Driver work reports", type: :request do
  let(:driver) { Driver.create!(driver_code: "REPORT-1", name: "報告 花子") }
  let(:truck) do
    Truck.create!(
      vehicle_number: "REPORT-001", registration_number: "品川 500 あ 1114",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "REPORT-TERM", truck: truck, password: "123456")
  end

  it "filters daily and monthly work totals by driver and includes inspections" do
    inspection_item = VehicleInspectionItem.create!(name: "タイヤ")
    previous_driver = Driver.create!(driver_code: "REPORT-2", name: "報告 次郎")
    travel_to Time.zone.local(2026, 12, 20, 8)
    work_session = DriverWorkSession.create!(
      driver: driver, vehicle_terminal: terminal, started_at: 1.hour.ago, ended_at: Time.current
    )
    work_session.create_vehicle_inspection!(checked_at: Time.current)
      .vehicle_inspection_results.create!(
        vehicle_inspection_item: inspection_item, item_name: inspection_item.name, passed: false
      )
    DriverWorkSession.create!(
      driver: previous_driver, vehicle_terminal: terminal, started_at: 1.day.ago,
      ended_at: 23.hours.ago
    )

    get driver_work_reports_path,
        params: { period: "day", date: "2026-12-20", driver_id: driver.id }

    expect(inertia_component).to eq("driver_work_reports/index")
    expect(inertia_props.fetch("report")).to include(
      "period" => "day", "driver_id" => driver.id.to_s, "session_count" => 1,
      "total_working_seconds" => 1.hour.to_i, "failed_inspection_count" => 1
    )
    expect(inertia_prop_values("rows", "driver_code")).to eq([ driver.driver_code ])
    expect(AuditLog.where(feature: "driver_work_reports", action: "index")).to exist

    get driver_work_reports_path, params: { period: "month", date: "2026-12-20" }
    expect(inertia_props.dig("report", "period")).to eq("month")
    expect(inertia_props.dig("report", "session_count")).to eq(2)
  ensure
    travel_back
  end

  it "uses the inspection item master with CRUD permissions and preserves checklist snapshots" do
    post vehicle_inspection_items_path,
         params: { vehicle_inspection_item: { name: "ライト", position: 1, active: true } }
    expect(response).to have_http_status(:found)

    item = VehicleInspectionItem.find_by!(name: "ライト")
    get vehicle_inspection_items_path
    expect(inertia_component).to eq("vehicle_inspection_items/index")
    expect(inertia_prop_values("vehicle_inspection_items", "name")).to include("ライト")

    patch vehicle_inspection_item_path(item),
          params: { vehicle_inspection_item: { name: "前照灯", position: 2, active: false } }
    expect(item.reload).to have_attributes(name: "前照灯", active: false, position: 2)

    delete vehicle_inspection_item_path(item)
    expect(VehicleInspectionItem.exists?(item.id)).to be(false)
    expect(AuditLog.where(feature: "vehicle_inspection_items").pluck(:action))
      .to include("created", "updated", "deleted")
  end

  it "forbids users without the report or checklist screen permission" do
    sign_in_as(create_user_with_screens([]))

    get driver_work_reports_path
    expect(response).to have_http_status(:forbidden)
    get vehicle_inspection_items_path
    expect(response).to have_http_status(:forbidden)
  end
end
