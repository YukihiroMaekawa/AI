# frozen_string_literal: true

class TicketApplication < ApplicationRecord
  include AuditLoggable
  audit_excluded_attributes %i[companion_names]

  belongs_to :sales_unit
  belongs_to :customer
  belongs_to :order, optional: true
  has_many :application_choices, -> { order(:priority) }, dependent: :destroy

  STATUSES = {
    "applying" => "抽選待ち",
    "won" => "当選",
    "lost" => "落選",
    "paid" => "入金済み",
    "expired" => "未入金失効"
  }.freeze

  validates :status, inclusion: { in: STATUSES.keys }
  validates :quantity, numericality: { only_integer: true, in: 1..4 }
  validates :payment_deadline_at, presence: true
  validates :customer_id, uniqueness: { scope: :sales_unit_id }
  validates :order_id, uniqueness: true, allow_nil: true
  validate :choice_count_and_priority
  validate :companion_count_matches_application

  def status_label
    STATUSES.fetch(status)
  end

  def winning_choice
    application_choices.detect { |choice| choice.result == "won" }
  end

  def has_unissued_digital_tickets?
    return true if status == "won"

    digital_lines = order&.order_lines&.select do |line|
      line.product_variant.ticket_issuance_method.in?(%w[qr convenience_store])
    end || []
    digital_lines.sum(&:quantity) > digital_lines.sum { |line| line.ticket_issuances.size }
  end

  private

  def choice_count_and_priority
    choices = application_choices.reject(&:marked_for_destruction?)
    errors.add(:application_choices, "希望公演を1件以上選択してください") if choices.empty?
    errors.add(:application_choices, "希望順位が重複しています") unless
      choices.map(&:priority).uniq.size == choices.size
  end

  def companion_count_matches_application
    names = companion_names.to_s.lines.map(&:strip).reject(&:blank?)
    return if names.size <= quantity.to_i - 1

    errors.add(:companion_names, "同行者は当選枚数から申込者分を除いた人数まで登録できます")
  end
end
