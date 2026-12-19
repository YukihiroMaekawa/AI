# frozen_string_literal: true

module VoiceCalls
  class AccessToken
    def self.call(identity:, ttl: 3600, valid_until: nil)
      return unless Configuration.enabled?

      grant = Twilio::JWT::AccessToken::VoiceGrant.new
      grant.outgoing_application_sid = Configuration.value("TWILIO_TWIML_APP_SID")
      grant.incoming_allow = true
      grant.push_credential_sid = Configuration.value("TWILIO_PUSH_CREDENTIAL_SID")

      Twilio::JWT::AccessToken.new(
        Configuration.value("TWILIO_ACCOUNT_SID"),
        Configuration.value("TWILIO_API_KEY_SID"),
        Configuration.value("TWILIO_API_KEY_SECRET"),
        [ grant ],
        identity: identity,
        ttl:,
        valid_until:
      ).to_jwt
    end
  end
end
