# frozen_string_literal: true

class Performance < ApplicationRecord
  include AuditLoggable

  belongs_to :tour
  belongs_to :venue
  has_many :application_choices, dependent: :restrict_with_error
  has_many :ticket_issuances, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: { scope: :tour_id }
  validates :starts_at, presence: true
  validates :ticket_capacity, numericality: { only_integer: true, greater_than: 0 }
  before_validation :lock_for_capacity_change, if: :will_save_change_to_ticket_capacity?
  before_validation :lock_for_event_details_change, if: :event_details_changed?
  validate :capacity_covers_allocated_tickets, if: :will_save_change_to_ticket_capacity?
  validate :event_details_unchanged_with_applications

  scope :ordered, -> { order(:starts_at, :id) }

  def label
    "#{code} #{venue.name} #{starts_at.in_time_zone.strftime('%Y-%m-%d %H:%M')}"
  end

  private

  def lock_for_capacity_change
    self.class.lock.find(id) if persisted?
  end

  def lock_for_event_details_change
    self.class.lock.find(id) if persisted?
  end

  def event_details_changed?
    %i[tour_id venue_id code starts_at].any? do |attribute|
      will_save_change_to_attribute?(attribute)
    end
  end

  def capacity_covers_allocated_tickets
    return unless persisted?

    reserved = application_choices.joins(ticket_application: :sales_unit)
                                  .where(result: "won")
                                  .where(
                                    "ticket_applications.status = 'paid' OR " \
                                    "(ticket_applications.status = 'won' AND " \
                                    "ticket_applications.payment_deadline_at > ?)",
                                    Time.current
                                  )
                                  .sum("ticket_applications.quantity")
    return if ticket_capacity.to_i >= reserved

    errors.add(:ticket_capacity, "は入金済み・入金期限内の当選枚数以上にしてください")
  end

  def event_details_unchanged_with_applications
    return unless application_choices.exists?
    return unless event_details_changed?

    errors.add(:base, "申込希望に使われている公演のツアー・会場・コード・日時は変更できません")
  end
end
