# frozen_string_literal: true

module DriverSessionAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_driver_session!
  end

  private

  def authenticate_driver_session!
    scheme, token = request.headers["Authorization"].to_s.split(" ", 2)
    @driver_session = DriverSession.active_for_token(token&.strip) if scheme&.casecmp?("Bearer")
    unless @driver_session
      return render json: { errors: [ "セッションの有効期限が切れています" ] },
                    status: :unauthorized
    end

    AuditContext.details = {
      driver_session_id: @driver_session.id,
      vehicle_terminal_id: @driver_session.vehicle_terminal_id,
      driver_code: @driver_session.driver.driver_code
    }
  end
end
