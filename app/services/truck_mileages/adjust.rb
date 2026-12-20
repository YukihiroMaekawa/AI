# frozen_string_literal: true

class TruckMileages::Adjust
  def self.call(truck:, mileage_date:, distance_km:, note:)
    truck.with_lock do
      entries = truck.mileage_entries
      raise uninitialized_mileage_error(truck) unless entries.exists?(entry_type: "initial")

      adjustment = entries.new(
        mileage_date: mileage_date,
        entry_type: "adjustment",
        distance_km: distance_km,
        note: note
      )
      adjustment.validate!
      if entries.sum(:distance_km) + adjustment.distance_km < 0
        adjustment.errors.add(:distance_km, "累計走行距離は0km未満にできません")
        raise ActiveRecord::RecordInvalid, adjustment
      end

      adjustment.save!
      adjustment
    end
  end

  def self.uninitialized_mileage_error(truck)
    record = TruckMileageEntry.new(truck: truck)
    record.errors.add(:base, "初期走行距離を登録してください")
    ActiveRecord::RecordInvalid.new(record)
  end
  private_class_method :uninitialized_mileage_error
end
