# frozen_string_literal: true

class TruckTrackingChannel < ApplicationCable::Channel
  STREAM = "truck_tracking"

  def subscribed
    return reject unless current_user&.can_access?("truck_tracking")

    stream_from STREAM
  end
end
