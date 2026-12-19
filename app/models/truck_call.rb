# frozen_string_literal: true

class TruckCall < ApplicationRecord
  include AuditLoggable

  STATUSES = %w[ringing completed busy no-answer failed canceled].freeze

  belongs_to :user, optional: true
  belongs_to :vehicle_terminal, optional: true

  validates :twilio_call_sid, presence: true, uniqueness: true
  validates :status, inclusion: { in: STATUSES }
  validates :duration_seconds, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                               allow_nil: true
end
