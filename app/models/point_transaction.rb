# frozen_string_literal: true

# ポイント台帳。付与・利用・返還・手動調整・失効・返品時の付与取消と
# その復元のたびに1行残し、処理後の残高も持つ。注文を物理削除しても
# 履歴が追えるよう、注文番号をスナップショットで保持する。手動調整と
# 失効は注文に紐付かず、手動調整は理由を残す。付与取消・復元は返品箱
# ごとに複数行残る（付与・利用・返還は注文に1回だけ、DB制約でも担保）。
class PointTransaction < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :kind

  KINDS = {
    "earned" => "付与",
    "redeemed" => "利用",
    "refunded" => "返還",
    "manual_increase" => "手動追加",
    "manual_decrease" => "手動削減",
    "expired" => "失効",
    "revoked" => "付与取消",
    "revocation_restored" => "付与取消の復元"
  }.freeze

  # 残高が増える種別（符号付きポイント表示の正）
  INCREASE_KINDS = %w[earned refunded manual_increase revocation_restored].freeze

  # 注文に紐付かない種別（注文番号スナップショットを持たない）
  ORDERLESS_KINDS = %w[manual_increase manual_decrease expired].freeze

  enum :kind, { earned: "earned", redeemed: "redeemed", refunded: "refunded",
                manual_increase: "manual_increase",
                manual_decrease: "manual_decrease", expired: "expired",
                revoked: "revoked", revocation_restored: "revocation_restored" },
       validate: true

  belongs_to :customer
  belongs_to :order, optional: true
  # 利用（redeemed）のロット消費内訳。返還時に元のロットへ戻すために使う
  has_many :point_lot_consumptions, dependent: :destroy

  # 注文に紐付く種別は注文番号スナップショット必須。
  # 手動調整・失効は注文を持たない
  validates :order_number, presence: true, unless: :orderless?
  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :balance_after, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :reason, length: { maximum: 255 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def orderless?
    ORDERLESS_KINDS.include?(kind)
  end

  def manual_adjustment?
    manual_increase? || manual_decrease?
  end

  # 符号付きポイント（増える種別は正、減る種別は負）
  def signed_points
    INCREASE_KINDS.include?(kind) ? points : -points
  end
end
