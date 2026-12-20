# frozen_string_literal: true

class Seat < ApplicationRecord
  include AuditLoggable

  belongs_to :venue
  has_many :ticket_issuances, dependent: :restrict_with_error

  validates :seat_type, presence: true, length: { maximum: 80 }
  validates :row_number, numericality: { only_integer: true, greater_than: 0 }
  validates :seat_number, numericality: { only_integer: true, greater_than: 0 }
  validates :seat_number, uniqueness: { scope: %i[venue_id seat_type row_number] }
  validate :details_unchanged_after_issuance
  validate :details_unchanged_while_winners_are_unissued
  before_destroy :prevent_destroy_while_winners_are_unissued

  scope :ordered, -> { joins(:venue).order("venues.code", :seat_type, :row_number, :seat_number) }

  FILTER_KEYS = %i[code name].freeze

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where(
      "concat(seats.seat_type, ' ', seats.row_number, '列', seats.seat_number, '番') ILIKE ?",
      "%#{code}%"
    ) if code.present?
    scope = scope.where("venues.name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  def label
    "#{seat_type} #{row_number}列#{seat_number}番"
  end

  private

  def details_unchanged_after_issuance
    return unless persisted? && ticket_issuances.exists?
    return unless will_save_change_to_venue_id? || will_save_change_to_seat_type? ||
                  will_save_change_to_row_number? || will_save_change_to_seat_number?

    errors.add(:base, "発券済み座席の内容は変更できません")
  end

  def details_unchanged_while_winners_are_unissued
    return unless seat_details_changed? && outstanding_winning_applications?

    errors.add(:base, "発券前の当選申込がある会場の座席は変更できません")
  end

  def prevent_destroy_while_winners_are_unissued
    return unless outstanding_winning_applications?

    errors.add(:base, "発券前の当選申込がある会場の座席は削除できません")
    throw :abort
  end

  def seat_details_changed?
    persisted? && (will_save_change_to_venue_id? || will_save_change_to_seat_type? ||
      will_save_change_to_row_number? || will_save_change_to_seat_number?)
  end

  def outstanding_winning_applications?
    source_venue_id = venue_id_in_database || venue_id
    performances = Performance.where(venue_id: source_venue_id).order(:id).lock.to_a
    return false if performances.empty?

    ApplicationChoice.joins(:ticket_application)
                     .where(performance_id: performances.map(&:id), result: "won")
                     .where(
                       "ticket_applications.status = 'paid' OR " \
                       "(ticket_applications.status = 'won' AND " \
                       "ticket_applications.payment_deadline_at > ?)",
                       Time.current
                     )
                     .includes(ticket_application: {
                                 order: {
                                   order_lines: [
                                     :ticket_issuances,
                                     { product_variant: { product: :product_plan } }
                                   ]
                                 }
                               })
                     .any? { |choice| choice.ticket_application.has_unissued_digital_tickets? }
  end
end
