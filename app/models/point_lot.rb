# frozen_string_literal: true

# ポイントの付与単位（ロット）。付与・手動追加のたびに1ロット作り、
# 付与日から6か月の有効期限を持つ。返還分は原則として元のロットへ
# 戻り（期限は延びない）、期限切れ分だけ猶予ロットになる。
# 利用・手動削減では期限の早いロットから
# 消費し（FEFO）、期限を過ぎた残りは失効バッチで残高から引かれる。
# 残高（customers.point_balance）は有効ロットの残り合計と常に一致させる
# （増減は Customers::CustomerPoints が一手に担う）。
class PointLot < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :source_kind, as: :source

  # 有効期限の長さ（付与日から何か月か）。期限の正はここ1か所
  EXPIRY_MONTHS = 6
  # 顧客詳細で「期限が近い」と表示する日数
  EXPIRING_SOON_DAYS = 30
  # 返還時に元のロットの期限を既に過ぎていた場合の猶予日数
  # （返還日からこの日数だけ有効なロットとして戻す）
  REFUND_GRACE_DAYS = 30

  SOURCE_KINDS = {
    "earned" => "付与",
    "refunded" => "返還",
    "manual_increase" => "手動追加",
    "revocation_restored" => "付与取消の復元",
    "migration" => "移行残高"
  }.freeze

  belongs_to :customer
  belongs_to :point_transaction, optional: true
  has_many :point_expiry_notices, dependent: :destroy, inverse_of: :point_lot
  has_many :point_lot_consumptions, dependent: :destroy

  validates :source_kind, inclusion: { in: SOURCE_KINDS.keys }
  validates :granted_points, numericality: { only_integer: true, greater_than: 0 }
  validates :remaining_points,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :expires_on, presence: true
  validate :remaining_not_exceed_granted

  # 残りのあるロット
  scope :available, -> { where("remaining_points > 0") }
  # 消費・失効の順序: 期限の早い順、同期限は付与の早い順
  scope :fefo, -> { order(expires_on: :asc, id: :asc) }
  # 有効期限日を過ぎたロット（期限日当日はまだ使える）
  scope :overdue, ->(today = Date.current) { available.where(expires_on: ...today) }
  # 期限が近いロット（期限日まで EXPIRING_SOON_DAYS 日以内、当日含む）
  scope :expiring_soon, lambda { |today = Date.current|
    available.where(expires_on: today..(today + EXPIRING_SOON_DAYS))
  }

  # 付与日に対する有効期限日（その日まで利用できる）
  def self.expires_on_for(granted_on)
    granted_on.advance(months: EXPIRY_MONTHS)
  end

  def expiring_soon?(today = Date.current)
    remaining_points.positive? && expires_on >= today &&
      expires_on <= today + EXPIRING_SOON_DAYS
  end

  private

  def remaining_not_exceed_granted
    return if granted_points.nil? || remaining_points.nil?
    return if remaining_points <= granted_points

    errors.add(:remaining_points, "は付与ポイントを超えられません")
  end
end
