# frozen_string_literal: true

class DriverSession < ApplicationRecord
  belongs_to :vehicle_terminal
  belongs_to :driver
  has_many :driver_work_sessions, through: :driver, source: :driver_work_sessions

  SESSION_DURATION = 24.hours
  CONTINUOUS_DRIVING_WARNING_AFTER = 4.hours

  def self.issue!(vehicle_terminal:, driver:)
    token = SecureRandom.urlsafe_base64(32)
    session = create!(
      vehicle_terminal: vehicle_terminal,
      driver: driver,
      token_digest: Digest::SHA256.hexdigest(token),
      expires_at: SESSION_DURATION.from_now,
      stopped: true
    )
    [ session, token ]
  end

  def self.active_for_token(token)
    return if token.blank?

    find_by(token_digest: Digest::SHA256.hexdigest(token), expires_at: Time.current..)
  end

  def continuous_driving_seconds(at: Time.current)
    return 0 if stopped? || driving_started_at.blank?

    [ (at - driving_started_at).to_i, 0 ].max
  end

  def continuous_driving_warning?(at: Time.current)
    continuous_driving_seconds(at: at) >= CONTINUOUS_DRIVING_WARNING_AFTER
  end
end
