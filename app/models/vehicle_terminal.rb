# frozen_string_literal: true

class VehicleTerminal < ApplicationRecord
  include AuditLoggable

  has_secure_password
  belongs_to :truck
  has_many :driver_sessions, dependent: :destroy
  has_many :driver_work_sessions, dependent: :restrict_with_error
  has_many :truck_messages, dependent: :restrict_with_error

  FILTER_KEYS = [].freeze

  validates :terminal_code, presence: true, uniqueness: true
  validates :password, presence: true, on: :create
  validates :password, format: { with: /\A\d{6}\z/ }, allow_blank: true

  scope :ordered, -> { order(:terminal_code) }

  def self.search
    ordered.includes(:truck)
  end

  def label
    "車両端末 #{terminal_code}"
  end
end
