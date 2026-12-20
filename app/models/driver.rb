# frozen_string_literal: true

class Driver < ApplicationRecord
  include AuditLoggable

  has_many :driver_sessions, dependent: :destroy
  has_many :driver_work_sessions, dependent: :restrict_with_error

  FILTER_KEYS = [].freeze

  validates :driver_code, presence: true, uniqueness: true
  validates :name, presence: true

  scope :ordered, -> { order(:driver_code) }

  def self.search
    ordered
  end

  def label
    "ドライバー #{driver_code} #{name}"
  end
end
