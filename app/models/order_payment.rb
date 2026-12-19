# frozen_string_literal: true

# 入金データ。実際に入金された記録だけを持つ（未入金の行は作らない）。
# 注文ごとに1件で、支払い方法と金額・入金日時を記録する。
# クレジットカードは出庫後のバッチ決済が成功したときだけ作られ、
# 他の支払い方法の入金登録は今後追加する。
class OrderPayment < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :payment_method

  # 支払い方法の正は Order::PAYMENT_METHODS（注文と共通）
  PAYMENT_METHODS = Order::PAYMENT_METHODS

  belongs_to :order

  validates :payment_method, presence: true, inclusion: { in: PAYMENT_METHODS.keys }
  validates :amount, presence: true,
                     numericality: { only_integer: true, greater_than: 0 }
  validates :received_at, presence: true
  validates :order_id, uniqueness: true
end
