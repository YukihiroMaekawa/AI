# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Driver work sessions", type: :request do
  let(:truck) do
    Truck.create!(
      vehicle_number: "WORK-001", registration_number: "品川 500 あ 1113",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "WORK-TERM", truck: truck, password: "123456")
  end
  let(:driver) { Driver.create!(driver_code: "WORK-DRIVER", name: "勤務 花子") }
  let(:driver_session_and_token) do
    DriverSession.issue!(vehicle_terminal: terminal, driver: driver)
  end
  let(:headers) { { "Authorization" => [ "Bearer", driver_session_and_token.last ].join(" ") } }

  it "requires a valid terminal session" do
    get "/api/v1/driver_session/work_session"

    expect(response).to have_http_status(:unauthorized)
  end

  it "records work, breaks, a complete vehicle inspection, and a driving warning" do
    mirror = VehicleInspectionItem.create!(name: "ミラー", position: 1)
    brakes = VehicleInspectionItem.create!(name: "ブレーキ", position: 2)
    travel_to Time.zone.local(2026, 12, 20, 8)

    get "/api/v1/driver_session/work_session", headers: headers
    expect(response_json).to include("state" => "not_started", "stopped" => true)

    patch "/api/v1/driver_session/status",
          params: { stopped: false }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json.fetch("errors")).to include("勤務を開始してください")

    post "/api/v1/driver_session/work_session/start", headers: headers
    expect(response_json).to include("state" => "working")
    session = driver_session_and_token.first

    patch "/api/v1/driver_session/status",
          params: { stopped: false }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    get "/api/v1/driver_session/work_session/inspection_items", headers: headers
    expect(response_json.fetch("items").pluck("name")).to eq(%w[ミラー ブレーキ])

    post "/api/v1/driver_session/work_session/inspection",
         params: { results: [ { item_id: mirror.id, passed: true } ] },
         headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post "/api/v1/driver_session/work_session/inspection",
         params: {
           results: [
             { item_id: mirror.id, passed: true },
             { item_id: brakes.id, passed: false, note: "異音あり" }
           ]
         }, headers: headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json.fetch("results").last).to include(
      "name" => "ブレーキ", "passed" => false, "note" => "異音あり"
    )

    patch "/api/v1/driver_session/status",
          params: { stopped: false }, headers: headers, as: :json
    expect(response).to have_http_status(:success)
    expect(session.reload.driving_started_at).to eq(Time.current)

    travel 4.hours
    get "/api/v1/driver_session/work_session", headers: headers
    expect(response_json).to include(
      "continuous_driving_seconds" => 4.hours.to_i,
      "continuous_driving_warning" => true
    )

    post "/api/v1/driver_session/work_session/break/start", headers: headers
    expect(response_json).to include("state" => "on_break", "stopped" => true)
    travel 30.minutes
    post "/api/v1/driver_session/work_session/break/end", headers: headers
    expect(response_json).to include("state" => "working")
    post "/api/v1/driver_session/work_session/end", headers: headers

    expect(response_json).to include("state" => "not_started")
    work_session = DriverWorkSession.last
    expect(work_session.driver_work_breaks.count).to eq(1)
    expect(work_session.driver_work_breaks.sole.ended_at).to be_present
    expect(work_session.working_seconds).to eq(4.hours.to_i)
    expect(AuditLog.where(feature: "driver_work_reports").pluck(:action))
      .to include("start_work", "start_break", "end_break", "end_work", "submit_inspection")
  ensure
    travel_back
  end

  private

  def response_json
    JSON.parse(response.body)
  end
end
