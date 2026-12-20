# frozen_string_literal: true

class TruckMileageEntry < ApplicationRecord
  include AuditLoggable

  belongs_to :truck

  ENTRY_TYPES = %w[initial tracking adjustment].freeze

  validates :entry_type, inclusion: { in: ENTRY_TYPES }
  validates :mileage_date, presence: true
  validates :distance_km, numericality: { greater_than_or_equal_to: 0 }, unless: :adjustment?
  validates :distance_km, numericality: true, if: :adjustment?
  validates :note, presence: true, if: :adjustment?
  validates :truck_id, uniqueness: { conditions: -> { where(entry_type: "initial") } },
                       if: :initial?
  validates :truck_id, uniqueness: { scope: %i[mileage_date entry_type] },
                       if: :tracking?

  def initial?
    entry_type == "initial"
  end

  def tracking?
    entry_type == "tracking"
  end

  def adjustment?
    entry_type == "adjustment"
  end

  def label
    "トラック走行距離 #{truck.vehicle_number}（#{mileage_date}）"
  end
end
