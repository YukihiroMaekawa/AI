# frozen_string_literal: true

class VehicleInspection < ApplicationRecord
  belongs_to :driver_work_session
  has_many :vehicle_inspection_results, dependent: :restrict_with_error

  scope :ordered, -> { order(checked_at: :desc, id: :desc) }
end
