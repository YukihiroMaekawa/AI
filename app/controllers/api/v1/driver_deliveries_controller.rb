# frozen_string_literal: true

module Api
  module V1
    class DriverDeliveriesController < ActionController::API
      include AuditLogging
      include DriverSessionAuthentication

      def index
        response.headers["Cache-Control"] = "no-store"
        render json: { deliveries: DriverDeliveries::Route.call(driver_session: @driver_session) }
      end

      def complete
        response.headers["Cache-Control"] = "no-store"
        visit_order = Integer(params[:visit_order], 10)
        completed = DriverDeliveries::Complete.call(
          driver_session: @driver_session,
          visit_order: visit_order
        )
        return render json: { errors: [ "配送先が見つかりません" ] }, status: :not_found unless completed

        render json: { deliveries: DriverDeliveries::Route.call(driver_session: @driver_session) }
      rescue ArgumentError, TypeError
        render json: { errors: [ "配送先が見つかりません" ] }, status: :not_found
      end

      private

      def audit_channel
        "api"
      end

      def audit_feature
        "driver_deliveries"
      end

    end
  end
end
