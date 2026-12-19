# frozen_string_literal: true

# 外部から取り込んだ入金記録。注文との照合は別処理で行うため、
# order_number は値として保持し、注文とは関連付けない。
class PaymentReceipt < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :payment_method

  PAYMENT_METHODS = Order::PAYMENT_METHODS.except("credit_card").freeze
  MAX_AMOUNT = 2_147_483_647

  validates :unique_key, presence: true, uniqueness: true
  validates :payment_method, presence: true, inclusion: { in: PAYMENT_METHODS.keys }
  validates :order_number, presence: true
  validates :amount, presence: true,
                     numericality: {
                       only_integer: true,
                       greater_than: 0,
                       less_than_or_equal_to: MAX_AMOUNT
                     }
  validates :received_at, presence: true
end
