# frozen_string_literal: true

# 注文に紐付くポイントの責務。残高の増減と台帳記録そのものは
# Customers::CustomerPoints 配下の実行クラスが担い、ここは注文のライフサイクル（登録・キャンセル・
# 削除）への配線と、ポイントにまつわる検証だけを持つ。
# 入口（画面・CSV・API）を問わずモデルで担保するため、コールバックで配線する。
module OrderPointHandling
  extend ActiveSupport::Concern

  included do
    validates :used_points, :earned_points,
              numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    validate :used_points_within_customer_balance, on: :create
    validate :customer_and_used_points_immutable, on: :update
    validate :cancelled_is_terminal, on: :update

    # ポイント利用は注文保存直前に残高から引き、台帳は保存後に残す
    before_create :redeem_points
    after_create :record_point_redemption
    # キャンセルへの遷移で利用ポイントを返す
    after_update :refund_points_if_cancelled
    before_destroy :refund_points_before_destroy
  end

  private

  # 登録時の利用ポイントは顧客残高の範囲内のみ。キャンセル済みで
  # 登録する注文ではポイントを使えない（返還済み状態との二重管理を避ける）
  def used_points_within_customer_balance
    return if used_points.to_i <= 0

    if cancelled?
      errors.add(:used_points, "はキャンセル済みの注文では使えません")
    elsif customer && customer.point_balance < used_points
      errors.add(:used_points, "がポイント残高（#{customer.point_balance}pt）を超えています")
    end
  end

  # 顧客と利用ポイントは登録時に精算済みのため、後から変更できない
  def customer_and_used_points_immutable
    if customer_id_changed?
      errors.add(:customer_id, "は注文登録後に変更できません")
    end
    errors.add(:used_points, "は注文登録後に変更できません") if used_points_changed?
  end

  # キャンセルは終端状態（返還済みポイントの再利用を防ぐ）
  def cancelled_is_terminal
    return unless status_was == "cancelled" && status != "cancelled"

    errors.add(:status, "はキャンセル後に変更できません")
  end

  def redeem_points
    throw(:abort) unless Customers::CustomerPoints::Redeem.call(self)
  end

  def record_point_redemption
    Customers::CustomerPoints::RecordRedemption.call(self)
  end

  def refund_points_if_cancelled
    return unless saved_change_to_status? && cancelled?

    Customers::CustomerPoints::Refund.call(self)
  end

  def refund_points_before_destroy
    Customers::CustomerPoints::Refund.call(self)
  end
end
