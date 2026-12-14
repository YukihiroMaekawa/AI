# frozen_string_literal: true

# 注文に紐付くポイントの責務。残高の増減と台帳記録そのものは
# Customers::CustomerPoints 配下の実行クラスが担い、ここは注文のライフサイクル（登録・キャンセル・
# 削除）への配線と、ポイントにまつわる検証だけを持つ。
# 入口（画面・CSV・API）を問わずモデルで担保するため、コールバックで配線する。
#
# 利用ポイントは 1pt = 1円の割引として注文合計から引く（計算は
# Orders::OrderAmount が正）。使える上限は「顧客のポイント残高」と
# 「注文金額（税込・クーポン割引後）」の小さい方。
module OrderPointHandling
  extend ActiveSupport::Concern

  included do
    validates :used_points, :earned_points,
              numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    validate :used_points_within_limits, on: :create
    validate :used_points_within_order_amount_on_lines_replaced, on: :update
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

  # 登録時の利用ポイントは、顧客残高と注文金額（クーポン割引後）の
  # 小さい方の範囲内のみ。キャンセル済みで登録する注文ではポイントを
  # 使えない（返還済み状態との二重管理を避ける）。価格未設定の明細を
  # 含む注文は割引額が決められないため、クーポンと同様に使えない
  def used_points_within_limits
    return if used_points.to_i <= 0
    return errors.add(:used_points, "はキャンセル済みの注文では使えません") if cancelled?
    return if customer.nil?

    if customer.point_balance < used_points
      errors.add(:used_points, "がポイント残高（#{customer.point_balance}pt）を超えています")
    end
    validate_used_points_within_order_amount
  end

  # 明細差し替え（注文編集）で注文金額が利用ポイントを下回る変更は
  # 受け付けない。利用ポイント自体は登録後に変更できないため、合計が
  # 負になる編集をここで止める。明細を作り直していない更新
  # （ステータス遷移など）は対象外で、既存注文の業務フローは止めない
  def used_points_within_order_amount_on_lines_replaced
    return if used_points.to_i <= 0
    return unless order_lines.any?(&:new_record?)

    validate_used_points_within_order_amount
  end

  def validate_used_points_within_order_amount
    return if order_lines.empty?

    cap = effective_amount_calculation.total_before_points
    return errors.add(:used_points, "は価格が未設定の商品を含む注文では使えません") if cap.nil?
    return if used_points <= cap

    errors.add(:used_points,
               "が注文金額（クーポン割引後 #{cap}円）を超えています。" \
               "使えるのは残高と注文金額の小さい方までです")
  end

  # 検証時点の金額計算。明細の単価スナップショットは明細の保存直前に
  # 写るため、まだ写っていない明細は商品マスターの現在価格で見る
  # （OrderLine の snapshot_price、クーポンの割引計算と同じ値）。
  # クーポン割引額は OrderCouponHandling の検証で確定済みのものを使う
  def effective_amount_calculation
    lines = order_lines.map do |line|
      unit_price = line.unit_price || line.product&.price
      tax_rate = line.tax_rate || line.product&.tax_rate
      EffectiveLine.new(unit_price: unit_price, tax_rate: tax_rate,
                        quantity: line.quantity,
                        coupon_discount_amount: line.coupon_discount_amount)
    end
    Orders::OrderAmount.new(lines, used_points: used_points)
  end

  # Orders::OrderAmount が読む形（priced? / amount / tax_rate /
  # coupon_discount_amount）に合わせた検証用の明細
  EffectiveLine = Struct.new(:unit_price, :tax_rate, :quantity,
                             :coupon_discount_amount, keyword_init: true) do
    def priced?
      unit_price.present?
    end

    def amount
      priced? ? quantity.to_i * unit_price : nil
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
