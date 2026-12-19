# frozen_string_literal: true

class DriverSession < ApplicationRecord
  belongs_to :vehicle_terminal
  belongs_to :driver

  SESSION_DURATION = 24.hours

  def self.issue!(vehicle_terminal:, driver:)
    token = SecureRandom.urlsafe_base64(32)
    session = create!(
      vehicle_terminal: vehicle_terminal,
      driver: driver,
      token_digest: Digest::SHA256.hexdigest(token),
      expires_at: SESSION_DURATION.from_now
    )
    [ session, token ]
  end

  def self.active_for_token(token)
    return if token.blank?

    find_by(token_digest: Digest::SHA256.hexdigest(token), expires_at: Time.current..)
  end
end
