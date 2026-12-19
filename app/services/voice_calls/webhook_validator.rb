# frozen_string_literal: true

module VoiceCalls
  class WebhookValidator
    def self.call(url:, params:, signature:, algorithm: nil)
      return false unless Configuration.enabled? && signature.present?

      Twilio::Security::RequestValidator.new(Configuration.value("TWILIO_AUTH_TOKEN"))
                                        .validate(url, params, signature, algorithm)
    end
  end
end
