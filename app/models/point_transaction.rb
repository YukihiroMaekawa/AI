# frozen_string_literal: true

# ポイント台帳。付与・利用・返還のたびに1行残し、処理後の残高も持つ。
# 注文を物理削除しても履歴が追えるよう、注文番号をスナップショットで保持する。
class PointTransaction < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :kind

  KINDS = {
    "earned" => "付与",
    "redeemed" => "利用",
    "refunded" => "返還"
  }.freeze

  enum :kind, { earned: "earned", redeemed: "redeemed", refunded: "refunded" },
       validate: true

  belongs_to :customer
  belongs_to :order, optional: true

  validates :order_number, presence: true
  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :balance_after, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
