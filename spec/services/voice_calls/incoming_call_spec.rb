# frozen_string_literal: true

require "rails_helper"

RSpec.describe VoiceCalls::IncomingCall do
  let(:user) do
    User.create!(
      email: "voice-admin@example.com", name: "管理者", role: Role.admin_role,
      confirmed_at: Time.current, password: "password1234", password_confirmation: "password1234"
    )
  end
  let(:truck) do
    Truck.create!(
      vehicle_number: "CALL-SVC-001", registration_number: "品川 500 あ 1111",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "CALL-SVC-TERM", truck: truck, password: "123456")
  end
  let(:parameters) do
    {
      "CallSid" => "CA-SERVICE",
      "From" => "client:admin-#{user.id}",
      "To" => "client:terminal-#{terminal.id}"
    }
  end

  before do
    allow(VoiceCalls::Configuration).to receive(:url)
      .and_return("https://voice.example.test/voice_calls/complete")
  end

  it "rejects a caller identity that is not an administrator user ID" do
    expect(described_class.call(params: parameters.merge("From" => "client:admin-invalid"))).to be_nil
  end

  it "rejects callers without truck edit permission" do
    role = Role.create!(name: "通話参照")
    role.replace_permissions!("trucks" => %w[read])
    staff = User.create!(
      email: "voice-reader@example.com", name: "担当者", role: role,
      confirmed_at: Time.current, password: "password1234", password_confirmation: "password1234"
    )
    caller = parameters.merge("From" => "client:admin-#{staff.id}")

    expect(described_class.call(params: caller)).to be_nil
  end

  it "returns TwiML and records the call once" do
    twiml = described_class.call(params: parameters)

    expect(twiml).to include("<Identity>terminal-#{terminal.id}</Identity>")
    expect(TruckCall.find_by!(twilio_call_sid: "CA-SERVICE"))
      .to have_attributes(user: user, vehicle_terminal: terminal, status: "ringing")
  end

  it "does not reset an existing call when Twilio retries the incoming callback" do
    TruckCall.create!(
      user: user, vehicle_terminal: terminal, twilio_call_sid: parameters["CallSid"],
      status: "completed", started_at: 1.minute.ago, ended_at: Time.current
    )

    expect(described_class.call(params: parameters)).to be_present
    expect(TruckCall.find_by!(twilio_call_sid: parameters["CallSid"]).status).to eq("completed")
  end
end
