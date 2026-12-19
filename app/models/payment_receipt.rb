# frozen_string_literal: true

# 外部から取り込んだ入金記録と注文との照合結果を持つ。
class PaymentReceipt < ApplicationRecord
  include AuditLoggable
  include HasLabels

  PAYMENT_METHODS = Order::PAYMENT_METHODS.except("credit_card").freeze
  MATCH_STATUSES = {
    "matched" => "照合済み",
    "unmatched" => "未照合",
    "mismatch" => "不一致"
  }.freeze
  MATCH_REASONS = {
    "order_not_found" => "注文がありません",
    "already_paid" => "すでに手入金済みです",
    "amount_mismatch" => "金額が違います",
    "payment_method_mismatch" => "支払い方法が違います"
  }.freeze
  MAX_AMOUNT = 2_147_483_647

  validates :unique_key, presence: true, uniqueness: true
  validates :payment_method, presence: true, inclusion: { in: PAYMENT_METHODS.keys }
  validates :order_number, presence: true
  validates :match_status, presence: true, inclusion: { in: MATCH_STATUSES.keys }
  validates :match_reason, inclusion: { in: MATCH_REASONS.keys }, allow_nil: true
  validates :amount, presence: true,
                     numericality: {
                       only_integer: true,
                       greater_than: 0,
                       less_than_or_equal_to: MAX_AMOUNT
                     }
  validates :received_at, presence: true

  belongs_to :order, primary_key: :order_number, foreign_key: :order_number, optional: true

  has_label :payment_method
  has_label :match_status
  has_label :match_reason

  FILTER_KEYS = %i[payment_method date_from date_to match_status].freeze

  def self.filtered(payment_method: nil, date_from: nil, date_to: nil, match_status: nil)
    scope = order(received_at: :desc, id: :desc)
    scope = scope.where(payment_method: payment_method) if PAYMENT_METHODS.key?(payment_method)
    scope = scope.where(match_status: match_status) if MATCH_STATUSES.key?(match_status)
    from = parse_date(date_from)
    to = parse_date(date_to)
    scope = scope.where(received_at: from.beginning_of_day..) if from
    scope = scope.where(received_at: ..to.end_of_day) if to
    scope
  end

  def self.parse_date(value)
    return if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
