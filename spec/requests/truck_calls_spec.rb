# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Truck calls", type: :request do
  let(:voice_environment) do
    {
      "TWILIO_ACCOUNT_SID" => "AC123",
      "TWILIO_API_KEY_SID" => "SK123",
      "TWILIO_API_KEY_SECRET" => "key-secret",
      "TWILIO_AUTH_TOKEN" => "auth-token",
      "TWILIO_TWIML_APP_SID" => "AP123",
      "TWILIO_PUSH_CREDENTIAL_SID" => "CR123",
      "TWILIO_PUBLIC_URL" => "https://voice.example.test"
    }
  end

  let(:truck) do
    Truck.create!(
      vehicle_number: "CALL-001", registration_number: "品川 500 あ 1111",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let!(:terminal) do
    VehicleTerminal.create!(terminal_code: "CALL-TERM", truck: truck, password: "123456")
  end

  around do |example|
    names = VoiceCalls::Configuration::REQUIRED_ENVIRONMENT_VARIABLES
    original = names.index_with { |name| ENV[name] }
    ENV.update(voice_environment)
    example.run
  ensure
    names.each do |name|
      original[name].present? ? ENV[name] = original[name] : ENV.delete(name)
    end
  end

  it "issues a browser token only when Twilio is configured" do
    user = User.find_by!(email: "admin@example.com")
    post truck_voice_token_path(truck)

    expect(response).to have_http_status(:success), response.body
    expect(response.headers["Cache-Control"]).to include("no-store")
    payload, = JWT.decode(response_json.fetch("token"), nil, false)
    expect(payload.dig("grants", "identity")).to eq("admin-#{user.id}")
    expect(payload.dig("grants", "voice", "outgoing", "application_sid")).to eq("AP123")
    expect(response_json.fetch("identity")).to eq("terminal-#{terminal.id}")

    ENV.delete("TWILIO_API_KEY_SECRET")
    post truck_voice_token_path(truck)
    expect(response).to have_http_status(:service_unavailable)
  end

  it "issues a mobile token for an authenticated driver session" do
    driver = Driver.create!(driver_code: "CALL-DRIVER", name: "運転 花子")
    session, token = DriverSession.issue!(vehicle_terminal: terminal, driver:)

    get "/api/v1/driver_session/voice_token",
        headers: { "Authorization" => "Bearer " + token }

    expect(response).to have_http_status(:success)
    payload, = JWT.decode(response_json.fetch("token"), nil, false)
    expect(payload.dig("grants", "identity")).to eq("terminal-#{session.vehicle_terminal_id}")
    expect(payload.fetch("exp")).to be <= session.expires_at.to_i
  end

  it "rejects unauthenticated or unauthorized token requests" do
    get "/api/v1/driver_session/voice_token"
    expect(response).to have_http_status(:unauthorized)

    user = create_user_with_screens([ "trucks" ], operations: %w[read])
    sign_in_as(user)
    post truck_voice_token_path(truck)
    expect(response).to have_http_status(:forbidden)
  end

  it "records calls from signed Twilio callbacks without contacting Twilio" do
    admin = User.find_by!(email: "admin@example.com")
    parameters = {
      "CallSid" => "CA123",
      "From" => "client:admin-#{admin.id}",
      "To" => "client:terminal-#{terminal.id}"
    }

    post "/voice_calls/incoming", params: parameters,
                                  headers: twilio_headers("/voice_calls/incoming", parameters)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("<Identity>terminal-#{terminal.id}</Identity>")
    call = TruckCall.find_by!(twilio_call_sid: "CA123")
    expect(call).to have_attributes(user: admin, vehicle_terminal: terminal, status: "ringing")
    expect(AuditLog.where(feature: "trucks", action: "incoming")).to be_present

    post "/voice_calls/complete",
         params: { "CallSid" => "CA123", "DialCallStatus" => "completed",
                   "DialCallDuration" => "42" },
         headers: twilio_headers(
           "/voice_calls/complete",
           { "CallSid" => "CA123", "DialCallStatus" => "completed", "DialCallDuration" => "42" }
         )

    expect(response).to have_http_status(:success)
    expect(call.reload).to have_attributes(status: "completed", duration_seconds: 42)
    expect(call.ended_at).to be_present
  end

  it "rejects unsigned Twilio callbacks" do
    post "/voice_calls/incoming",
         params: { "CallSid" => "CA123", "From" => "client:admin-1",
                   "To" => "client:terminal-1" }

    expect(response).to have_http_status(:unauthorized)
    expect(TruckCall.find_by(twilio_call_sid: "CA123")).to be_nil
  end

  def response_json
    JSON.parse(response.body)
  end

  def twilio_headers(path, params)
    validator = Twilio::Security::RequestValidator.new("auth-token")
    signature = validator.build_signature_for("#{ENV.fetch('TWILIO_PUBLIC_URL')}#{path}", params)
    { "X-Twilio-Signature" => signature }
  end
end
