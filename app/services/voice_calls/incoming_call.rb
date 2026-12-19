# frozen_string_literal: true

module VoiceCalls
  class IncomingCall
    def self.call(params:)
      caller_identity = client_identity(params["From"])
      terminal_identity = client_identity(params["To"])
      user_id = caller_identity&.delete_prefix("admin-")
      terminal_id = terminal_identity&.delete_prefix("terminal-")
      return unless user_id&.match?(/\A\d+\z/) && terminal_id&.match?(/\A\d+\z/)

      user = User.active.confirmed.includes(:role).find_by(id: user_id)
      terminal = VehicleTerminal.find_by(id: terminal_id)
      return unless user&.can?("trucks", "update") && terminal && params["CallSid"].present?

      call = TruckCall.find_or_initialize_by(twilio_call_sid: params["CallSid"])
      if call.new_record?
        call.assign_attributes(user:, vehicle_terminal: terminal, status: "ringing",
                               started_at: Time.current)
        return unless call.save
      end

      response = Twilio::TwiML::VoiceResponse.new do |voice_response|
        voice_response.dial(
          action: Configuration.url("/voice_calls/complete"),
          method: "POST",
          answer_on_bridge: true
        ) do |dial|
          dial.client do |client|
            client.identity(terminal_identity)
          end
        end
      end
      response.to_s
    end

    def self.client_identity(value)
      value.to_s.delete_prefix("client:").presence
    end
    private_class_method :client_identity
  end
end
