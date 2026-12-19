# frozen_string_literal: true

module VoiceCalls
  class CompleteCall
    STATUSES = %w[completed busy no-answer failed canceled].freeze

    def self.call(params:)
      call = TruckCall.find_by(twilio_call_sid: params["CallSid"])
      return unless call

      status = params["DialCallStatus"].to_s
      duration = Integer(params["DialCallDuration"], 10) if params["DialCallDuration"].present?
      return unless STATUSES.include?(status) && (!duration || duration >= 0)

      call.update(status:, duration_seconds: duration, ended_at: Time.current)
    rescue ArgumentError
      false
    end
  end
end
