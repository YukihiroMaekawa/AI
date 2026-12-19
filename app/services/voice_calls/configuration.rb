# frozen_string_literal: true

module VoiceCalls
  class Configuration
    REQUIRED_ENVIRONMENT_VARIABLES = %w[
      TWILIO_ACCOUNT_SID TWILIO_API_KEY_SID TWILIO_API_KEY_SECRET TWILIO_AUTH_TOKEN
      TWILIO_TWIML_APP_SID TWILIO_PUSH_CREDENTIAL_SID TWILIO_PUBLIC_URL
    ].freeze

    def self.enabled?
      REQUIRED_ENVIRONMENT_VARIABLES.all? { |name| ENV[name].present? }
    end

    def self.value(name)
      ENV.fetch(name)
    end

    def self.url(path)
      "#{value('TWILIO_PUBLIC_URL').delete_suffix('/')}#{path}"
    end
  end
end
