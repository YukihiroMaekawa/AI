# frozen_string_literal: true

class VoiceCallsController < ApplicationController
  skip_before_action :require_login
  skip_before_action :authorize_screen
  skip_before_action :verify_authenticity_token

  def incoming
    return head :service_unavailable unless VoiceCalls::Configuration.enabled?
    return head :unauthorized unless valid_twilio_request?

    twiml = VoiceCalls::IncomingCall.call(params: request.request_parameters)
    return head :unprocessable_entity unless twiml

    render plain: twiml, content_type: "text/xml"
  end

  def complete
    return head :service_unavailable unless VoiceCalls::Configuration.enabled?
    return head :unauthorized unless valid_twilio_request?

    VoiceCalls::CompleteCall.call(params: request.request_parameters)
    render plain: Twilio::TwiML::VoiceResponse.new.to_s, content_type: "text/xml"
  end

  private

  def valid_twilio_request?
    VoiceCalls::WebhookValidator.call(
      url: VoiceCalls::Configuration.url(request.fullpath),
      params: request.request_parameters,
      signature: request.headers[Twilio::Security::RequestValidator::SIGNATURE_HEADER],
      algorithm: Twilio::Security::RequestValidator.signature_algorithm(
        request.headers[Twilio::Security::RequestValidator::SIGNATURE_SETTINGS_HEADER]
      )
    )
  end
end
