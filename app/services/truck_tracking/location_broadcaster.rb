# frozen_string_literal: true

class TruckTracking::LocationBroadcaster
  def self.call(truck_id)
    truck = TruckTracking::Dashboard.call.find { |item| item[:id] == truck_id }
    return unless truck

    ActionCable.server.broadcast(TruckTrackingChannel::STREAM, { truck: truck })
  rescue StandardError => e
    Rails.logger.error("トラックの位置情報配信に失敗しました: #{e.class}: #{e.message}")
  end
end
