# frozen_string_literal: true

class VehicleInspectionResult < ApplicationRecord
  belongs_to :vehicle_inspection
  belongs_to :vehicle_inspection_item

  validates :item_name, presence: true
  validates :passed, inclusion: { in: [ true, false ] }
end
