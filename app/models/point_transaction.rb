# frozen_string_literal: true

# ポイント台帳。付与・利用・返還・失効のたびに1行残し、処理後の残高も持つ。
# 注文を物理削除しても履歴が追えるよう、注文番号をスナップショットで保持する。
# 失効は注文に紐付かないため注文番号を持たない。
class PointTransaction < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :kind

  KINDS = {
    "earned" => "付与",
    "redeemed" => "利用",
    "refunded" => "返還",
    "expired" => "失効"
  }.freeze

  # 注文に紐付かない種別（注文番号スナップショットを持たない）
  ORDERLESS_KINDS = %w[expired].freeze

  enum :kind, { earned: "earned", redeemed: "redeemed", refunded: "refunded",
                expired: "expired" },
       validate: true

  belongs_to :customer
  belongs_to :order, optional: true

  validates :order_number, presence: true, unless: :orderless?

  def orderless?
    ORDERLESS_KINDS.include?(kind)
  end

  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :balance_after, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
