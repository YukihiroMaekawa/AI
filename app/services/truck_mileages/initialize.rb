# frozen_string_literal: true

class TruckMileages::Initialize
  def self.call(truck:, distance_km:)
    truck.with_lock do
      truck.mileage_entries.create!(
        mileage_date: Date.current,
        entry_type: "initial",
        distance_km: distance_km
      )
    end
  end
end
