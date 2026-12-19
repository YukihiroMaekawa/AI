# frozen_string_literal: true

class TruckMessagesChannel < ApplicationCable::Channel
  def subscribed
    terminal_id = params[:vehicle_terminal_id].to_i
    return reject unless VehicleTerminal.exists?(id: terminal_id)
    return reject unless authorized_for_terminal?(terminal_id)

    stream_from "truck_messages:vehicle_terminal:#{terminal_id}"
  end

  private

  def authorized_for_terminal?(terminal_id)
    return driver_session.vehicle_terminal_id == terminal_id if driver_session

    current_user&.can_access?("truck_messages")
  end

  def driver_session
    connection.driver_session
  end
end
