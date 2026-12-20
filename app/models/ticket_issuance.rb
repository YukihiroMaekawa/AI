# frozen_string_literal: true

class TicketIssuance < ApplicationRecord
  include AuditLoggable

  belongs_to :order_line
  belongs_to :performance, optional: true
  belongs_to :seat, optional: true

  audit_excluded_attributes %i[ticket_code]

  validates :issuance_method, inclusion: { in: %w[qr convenience_store] }
  validates :ticket_code, presence: true, uniqueness: true
  validates :issued_at, presence: true
  validate :seat_and_performance_are_assigned_together
  validate :seat_venue_matches_performance

  def checked_in?
    checked_in_at.present?
  end

  private

  def seat_and_performance_are_assigned_together
    return if seat_id.blank? == performance_id.blank?

    errors.add(:seat, "と公演は同時に設定してください")
  end

  def seat_venue_matches_performance
    return if seat.nil? || performance.nil? || seat.venue_id == performance.venue_id

    errors.add(:seat, "は公演会場の座席を選択してください")
  end
end
