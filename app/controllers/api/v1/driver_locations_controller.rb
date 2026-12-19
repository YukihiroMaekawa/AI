# frozen_string_literal: true

module Api
  module V1
    class DriverLocationsController < ActionController::API
      include AuditLogging

      def update
        session = DriverSession.active_for_token(bearer_token)
        return render json: { errors: [ "セッションの有効期限が切れています" ] },
                      status: :unauthorized unless session

        TruckTracking::LocationUpdate.call(
          truck: session.vehicle_terminal.truck,
          latitude: params[:latitude],
          longitude: params[:longitude]
        )
        head :no_content
      rescue ArgumentError
        render json: { errors: [ "位置情報の形式が正しくありません" ] },
               status: :unprocessable_entity
      end

      private

      def audit_channel
        "api"
      end

      def audit_feature
        "truck_tracking"
      end

      def audit_action_name
        "update"
      end

      def audit_request_result(status)
        return "failure" if status && status >= 400

        "success"
      end

      def bearer_token
        scheme, token = request.headers["Authorization"].to_s.split(" ", 2)
        return unless scheme&.casecmp?("Bearer")

        token&.strip.presence
      end
    end
  end
end
