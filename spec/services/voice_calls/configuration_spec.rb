# frozen_string_literal: true

require "rails_helper"

RSpec.describe VoiceCalls::Configuration do
  let(:values) do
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

  around do |example|
    names = described_class::REQUIRED_ENVIRONMENT_VARIABLES
    original = names.index_with { |name| ENV[name] }
    ENV.update(values)
    example.run
  ensure
    names.each do |name|
      original[name].present? ? ENV[name] = original[name] : ENV.delete(name)
    end
  end

  it "enables calls only when all required environment values are present" do
    expect(described_class.enabled?).to be(true)
    ENV.delete("TWILIO_AUTH_TOKEN")
    expect(described_class.enabled?).to be(false)
    expect(VoiceCalls::AccessToken.call(identity: "admin-1")).to be_nil
    expect(VoiceCalls::WebhookValidator.call(
      url: "https://voice.example.test/voice_calls/incoming",
      params: {},
      signature: "invalid"
    )).to be(false)
  end

  it "builds callback URLs from the configured public base URL" do
    expect(described_class.url("/voice_calls/incoming"))
      .to eq("https://voice.example.test/voice_calls/incoming")
  end
end
