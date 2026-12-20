# frozen_string_literal: true

class TicketIssuance < ApplicationRecord
  include AuditLoggable

  belongs_to :order_line

  audit_excluded_attributes %i[ticket_code]

  validates :issuance_method, inclusion: { in: %w[qr convenience_store] }
  validates :ticket_code, presence: true, uniqueness: true
  validates :issued_at, presence: true

  def checked_in?
    checked_in_at.present?
  end
end
