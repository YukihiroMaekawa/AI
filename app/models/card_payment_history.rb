# frozen_string_literal: true

# クレジットカードのやり取り履歴。注文時の1円与信・その取り消しと、
# 出庫後のバッチ決済の成否を1操作1行で残す。決済が失敗しても
# 履歴には残り、入金データ（OrderPayment）は作られない。
class CardPaymentHistory < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :kind
  has_label :status

  KINDS = {
    "authorization" => "1円与信",
    "authorization_cancellation" => "1円与信取り消し",
    "charge" => "決済"
  }.freeze

  STATUSES = {
    "succeeded" => "成功",
    "failed" => "失敗"
  }.freeze

  belongs_to :order

  enum :kind, { authorization: "authorization",
                authorization_cancellation: "authorization_cancellation",
                charge: "charge" }, validate: true
  enum :status, { succeeded: "succeeded", failed: "failed" },
       prefix: :status, validate: true

  validates :amount, presence: true,
                     numericality: { only_integer: true,
                                     greater_than_or_equal_to: 0 }

  scope :recent_first, -> { order(created_at: :desc, id: :desc) }
end
