# frozen_string_literal: true

require "rails_helper"

RSpec.describe VoiceCalls::CompleteCall do
  let(:call_record) do
    TruckCall.create!(twilio_call_sid: "CA-COMPLETE", status: "ringing", started_at: 1.minute.ago)
  end

  it "stores a valid final status, duration, and end time" do
    expect(described_class.call(
      params: {
        "CallSid" => call_record.twilio_call_sid,
        "DialCallStatus" => "completed",
        "DialCallDuration" => "42"
      }
    )).to be(true)

    expect(call_record.reload).to have_attributes(status: "completed", duration_seconds: 42)
    expect(call_record.ended_at).to be_present
  end

  it "ignores unknown calls and unsupported statuses" do
    expect(described_class.call(params: { "CallSid" => "missing" })).to be_nil
    expect(described_class.call(
      params: { "CallSid" => call_record.twilio_call_sid, "DialCallStatus" => "in-progress" }
    )).to be_nil
    expect(call_record.reload.status).to eq("ringing")
  end

  it "rejects negative or malformed durations" do
    expect(described_class.call(
      params: {
        "CallSid" => call_record.twilio_call_sid,
        "DialCallStatus" => "completed",
        "DialCallDuration" => "-1"
      }
    )).to be_nil
    expect(described_class.call(
      params: {
        "CallSid" => call_record.twilio_call_sid,
        "DialCallStatus" => "completed",
        "DialCallDuration" => "invalid"
      }
    )).to be(false)
  end
end
