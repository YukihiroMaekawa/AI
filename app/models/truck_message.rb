# frozen_string_literal: true

class TruckMessage < ApplicationRecord
  include AuditLoggable

  belongs_to :vehicle_terminal
  belongs_to :driver_session, optional: true

  enum :sender_type, { admin: "admin", driver: "driver" }
  enum :message_kind, { free_text: "free_text", template: "template" }

  validates :sender_name, :content, presence: true
  validates :content, length: { maximum: 1000 }

  scope :chronological, -> { order(:created_at, :id) }
end
