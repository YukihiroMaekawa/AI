# frozen_string_literal: true

module Api
  module V1
    class DriverSessionsController < ActionController::API
      include AuditLogging

      LOGIN_LIMIT = 5
      LOGIN_RATE_LIMIT_PREFIX = "driver_login"

      before_action :enforce_login_rate_limit!, only: :create

      def show
        session = DriverSession.active_for_token(bearer_token)
        return render json: { errors: [ "セッションの有効期限が切れています" ] },
                      status: :unauthorized unless session

        render json: {
          driver: { code: session.driver.driver_code, name: session.driver.name },
          truck: { vehicle_number: session.vehicle_terminal.truck.vehicle_number },
          vehicle_terminal_id: session.vehicle_terminal_id,
          stopped: session.stopped?,
          expires_at: session.expires_at.iso8601
        }
      end

      def create
        terminal = VehicleTerminal.find_by(terminal_code: params[:terminal_code])
        driver = Driver.find_by(driver_code: params[:driver_code])
        return authentication_failed unless terminal&.authenticate(params[:password]) && driver

        session, token = DriverSession.issue!(vehicle_terminal: terminal, driver: driver)
        TruckTracking::LocationBroadcaster.call(terminal.truck_id)
        render json: {
          token: token,
          driver: { code: driver.driver_code, name: driver.name },
          truck: { vehicle_number: terminal.truck.vehicle_number },
          vehicle_terminal_id: terminal.id,
          stopped: session.stopped?,
          expires_at: session.expires_at.iso8601
        }, status: :created
      end

      def voice_token
        session = DriverSession.active_for_token(bearer_token)
        return render json: { errors: [ "セッションの有効期限が切れています" ] },
                      status: :unauthorized unless session
        return render json: { errors: [ "Twilio通話は設定されていません" ] },
                      status: :service_unavailable unless VoiceCalls::Configuration.enabled?

        response.headers["Cache-Control"] = "no-store"
        render json: {
          token: VoiceCalls::AccessToken.call(
            identity: "terminal-#{session.vehicle_terminal_id}",
            valid_until: session.expires_at.to_i
          )
        }
      end

      private

      def audit_channel
        "api"
      end

      def audit_action_name
        action_name == "create" ? "login" : action_name
      end

      def bearer_token
        scheme, token = request.headers["Authorization"].to_s.split(" ", 2)
        return unless scheme&.casecmp?("Bearer")

        token&.strip.presence
      end

      def enforce_login_rate_limit!
        identifier = request.remote_ip
        result = ApiRateLimiter.check(identifier, limit: LOGIN_LIMIT,
                                      key_prefix: LOGIN_RATE_LIMIT_PREFIX, fail_open: false)
        return if result.allowed?

        headers["Retry-After"] = result.retry_after.to_s if result.retry_after
        render json: { errors: [ "試行回数の上限を超えました。しばらく待ってから再試行してください" ] },
               status: :too_many_requests
      end

      def authentication_failed
        render json: { errors: [ "ドライバーIDまたはパスワードが正しくありません" ] },
               status: :unauthorized
      end
    end
  end
end
