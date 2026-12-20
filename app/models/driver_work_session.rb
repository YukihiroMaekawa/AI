# frozen_string_literal: true

class DriverWorkSession < ApplicationRecord
  belongs_to :driver
  belongs_to :vehicle_terminal
  has_many :driver_work_breaks, dependent: :restrict_with_error
  has_one :vehicle_inspection, dependent: :restrict_with_error

  scope :ordered, -> { order(started_at: :desc, id: :desc) }

  def current_break
    driver_work_breaks.find_by(ended_at: nil)
  end

  def working_seconds(at: Time.current)
    finish = ended_at || at
    elapsed = finish - started_at
    break_seconds = driver_work_breaks.sum do |work_break|
      break_finish = [ work_break.ended_at || at, finish ].min
      break_start = [ work_break.started_at, started_at ].max
      [ break_finish - break_start, 0 ].max
    end
    [ elapsed - break_seconds, 0 ].max.to_i
  end
end
