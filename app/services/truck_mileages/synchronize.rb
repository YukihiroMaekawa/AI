# frozen_string_literal: true

class TruckMileages::Synchronize
  class HistoryUnavailable < StandardError; end
  class InsufficientHistory < StandardError; end

  def self.call(truck:, mileage_date:, history_client: TruckTracking::History.new)
    raise uninitialized_mileage_error(truck) unless truck.mileage_entries.exists?(entry_type: "initial")
    raise HistoryUnavailable unless history_client.enabled?

    locations = history_client.call(
      truck_id: truck.id,
      from: mileage_date.beginning_of_day,
      to: mileage_date.end_of_day
    )
    raise InsufficientHistory if locations.size < 2

    distance_km = TruckTracking::Distance.call(locations: locations)

    truck.with_lock do
      entry = truck.mileage_entries.find_or_initialize_by(
        mileage_date: mileage_date,
        entry_type: "tracking"
      )
      entry.distance_km = distance_km
      entry.save!
      entry
    end
  end

  def self.uninitialized_mileage_error(truck)
    record = TruckMileageEntry.new(truck: truck)
    record.errors.add(:base, "初期走行距離を登録してください")
    ActiveRecord::RecordInvalid.new(record)
  end
  private_class_method :uninitialized_mileage_error
end
