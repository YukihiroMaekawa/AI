# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Driver sessions", type: :request do
  let(:redis) { FakeRedis.new }
  let(:truck) do
    Truck.create!(
      vehicle_number: "MOB-001", registration_number: "品川 500 あ 1111",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "TERM-001", truck: truck, password: "123456")
  end
  let(:driver) { Driver.create!(driver_code: "DR-A/任意", name: "運転 花子") }
  let(:credentials) do
    { terminal_code: terminal.terminal_code, driver_code: driver.driver_code, password: "123456" }
  end

  before do
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)
  end

  it "authenticates a driver, issues a hashed token, and records no password" do
    expect(TruckTracking::LocationBroadcaster).to receive(:call).with(truck.id)
    post "/api/v1/driver_sessions", params: credentials, as: :json

    expect(response).to have_http_status(:created)
    body = response_json
    session = DriverSession.find_by!(driver: driver)
    expect(session.token_digest).to eq(Digest::SHA256.hexdigest(body.fetch("token")))
    expect(body.dig("driver", "name")).to eq(driver.name)
    expect(body.dig("truck", "vehicle_number")).to eq(truck.vehicle_number)
    expect(body.fetch("expires_at")).to be_present
    expect(AuditLog.where(feature: "vehicle_terminals", action: "login").last.result).to eq("success")
    expect(AuditLog.where(feature: "vehicle_terminals").last.attributes.to_json).not_to include("123456")
  end

  it "rejects an incorrect password without revealing which credential failed" do
    post "/api/v1/driver_sessions", params: credentials.merge(password: "000000"), as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(response_json.fetch("errors").first).to include("ドライバーIDまたはパスワード")
    expect(DriverSession.count).to eq(0)
    expect(AuditLog.where(feature: "vehicle_terminals", action: "login").last.result).to eq("failure")
  end

  it "limits repeated login attempts" do
    5.times do
      post "/api/v1/driver_sessions", params: credentials.merge(password: "000000"), as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    post "/api/v1/driver_sessions", params: credentials, as: :json
    expect(response).to have_http_status(:too_many_requests)
    expect(response.headers["Retry-After"]).to eq("60")
  end

  it "rejects login attempts when the rate-limit store is unavailable" do
    broken_redis = instance_double(Redis)
    allow(broken_redis).to receive(:eval)
      .and_raise(Redis::CannotConnectError, "Redis unavailable")
    allow(ApiRateLimiter).to receive(:redis).and_return(broken_redis)

    post "/api/v1/driver_sessions", params: credentials, as: :json

    expect(response).to have_http_status(:too_many_requests)
  end

  it "keeps sessions valid for 24 hours and rejects expired tokens" do
    travel_to Time.zone.local(2026, 12, 19, 12)
    post "/api/v1/driver_sessions", params: credentials, as: :json
    token = response_json.fetch("token")
    expect(DriverSession.last.expires_at).to eq(24.hours.from_now)

    headers = { "Authorization" => [ "Bearer", token ].join(" ") }
    get "/api/v1/driver_session", headers: headers
    expect(response).to have_http_status(:success)

    travel 24.hours + 1.second
    get "/api/v1/driver_session", headers: headers
    expect(response).to have_http_status(:unauthorized)
  ensure
    travel_back
  end

  private

  def response_json
    JSON.parse(response.body)
  end
end
