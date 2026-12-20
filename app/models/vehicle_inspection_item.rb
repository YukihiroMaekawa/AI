# frozen_string_literal: true

class VehicleInspectionItem < ApplicationRecord
  include AuditLoggable

  FILTER_KEYS = [].freeze

  has_many :vehicle_inspection_results, dependent: :restrict_with_error

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(:position, :id) }
  scope :active_ordered, -> { where(active: true).ordered }
  scope :search, -> { ordered }

  def label
    "車両点検項目 #{name}"
  end
end
