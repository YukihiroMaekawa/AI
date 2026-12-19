# frozen_string_literal: true

class TruckTerminalStatusBroadcaster
  def self.call(vehicle_terminal, stopped:)
    ActionCable.server.broadcast(
      "truck_messages:vehicle_terminal:#{vehicle_terminal.id}",
      { stopped: stopped }
    )
    TruckTracking::LocationBroadcaster.call(vehicle_terminal.truck_id)
  rescue StandardError => e
    Rails.logger.error("車両端末の停止状態配信に失敗しました: #{e.class}: #{e.message}")
  end
end
