# frozen_string_literal: true

class TruckMessageBroadcaster
  def self.call(message)
    ActionCable.server.broadcast(
      "truck_messages:vehicle_terminal:#{message.vehicle_terminal_id}",
      { message: TruckMessageSerializer.call(message) }
    )
  rescue StandardError => e
    Rails.logger.error("トラックメッセージの配信に失敗しました: #{e.class}: #{e.message}")
  end
end
