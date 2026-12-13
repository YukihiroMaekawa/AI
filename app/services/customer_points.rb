# frozen_string_literal: true

# 顧客ポイントの残高増減と台帳記録を一手に担うサービス。
# お金に準ずる値のため、すべての増減で顧客行をロックしてから
# 残高を確認・更新し、台帳（PointTransaction）を同じトランザクションで残す。
# 付与・返還は注文側の処理済み日時と台帳の一意制約で二重実行を防ぐ。
class CustomerPoints
  # 手動調整の入力エラー（画面ではメッセージをそのまま表示する）
  class InvalidAdjustment < StandardError; end
  # 手動削減が残高を超えた
  class ExceedsBalance < StandardError; end

  # 手動調整の方向（増やす・減らす）
  ADJUST_DIRECTIONS = %w[increase decrease].freeze

  class << self
    # 注文登録時のポイント利用（注文保存の直前）。
    # 残高不足なら注文にエラーを付けて保存を止める（false を返す）。
    # 台帳は注文IDが確定する保存後に record_redemption! で残す。
    def redeem_before_create(order)
      return true if order.used_points.to_i <= 0

      customer = order.customer
      customer.lock!
      if customer.point_balance < order.used_points
        order.errors.add(:used_points, "がポイント残高（#{customer.point_balance}pt）を超えています")
        return false
      end

      customer.update!(point_balance: customer.point_balance - order.used_points)
      order.instance_variable_set(:@point_balance_after_redeem, customer.point_balance)
      true
    end

    # 利用の台帳記録（注文保存後）。残高は redeem_before_create で減算済み。
    def record_redemption!(order)
      return if order.used_points.to_i <= 0
      return if PointTransaction.exists?(order_id: order.id, kind: "redeemed")

      balance_after = order.instance_variable_get(:@point_balance_after_redeem)
      balance_after = order.customer.reload.point_balance if balance_after.nil?
      PointTransaction.create!(
        customer: order.customer, order: order, order_number: order.order_number,
        kind: "redeemed", points: order.used_points, balance_after: balance_after
      )
    end

    # キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
    # （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
    def refund!(order)
      return if order.used_points.to_i <= 0 || order.points_earned_at.present?

      customer = order.customer
      customer.lock!
      # ロック待ちの間に別処理が返還済みにしていないか、DBの最新値で確認する
      return if Order.where(id: order.id).pick(:points_refunded_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "refunded")

      customer.update!(point_balance: customer.point_balance + order.used_points)
      PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "refunded", points: order.used_points,
        balance_after: customer.point_balance
      )
      order.update_columns(points_refunded_at: Time.current, updated_at: Time.current)
    end

    # 出荷完了時の付与（税込金額 × ランク別還元率、1pt未満切り捨て）。
    # ランクは当該注文を含む累計購入金額で判定する（CustomerRank 参照）。
    # 価格未設定の注文は金額未確定のため付与しない。
    # 全箱出荷完了の遷移で1回だけ呼ぶ想定だが、
    # 処理済み日時と台帳の一意制約でも二重付与を防ぐ。
    def earn!(order)
      customer = order.customer
      customer.lock!
      points = earn_points(order, customer)
      return if points <= 0
      return if Order.where(id: order.id).pick(:points_earned_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "earned")

      customer.update!(point_balance: customer.point_balance + points)
      PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "earned", points: points, balance_after: customer.point_balance
      )
      order.update_columns(earned_points: points, points_earned_at: Time.current,
                           updated_at: Time.current)
      order.earned_points = points
      order.points_earned_at = Time.current
    end

    # 顧客詳細画面からの手動増減。理由付きで台帳に残し、作られた台帳行を返す。
    # direction: "increase"（増やす）/ "decrease"（減らす）
    # points: 1以上の整数（整数文字列も可）。残高がマイナスになる減算は不可。
    def adjust!(customer, direction:, points:, reason: nil)
      kind = adjustment_kind!(direction)
      amount = adjustment_amount!(points)
      normalized_reason = normalize_reason!(reason)

      transaction = nil
      Customer.transaction do
        customer.lock!
        new_balance = adjusted_balance!(customer, kind, amount)
        customer.update!(point_balance: new_balance)
        transaction = PointTransaction.create!(
          customer: customer, kind: kind, points: amount,
          balance_after: new_balance, reason: normalized_reason
        )
      end
      transaction
    end

    private

    # 手動調整の方向を台帳の種別へ寄せる（不正な方向はエラー）
    def adjustment_kind!(direction)
      unless ADJUST_DIRECTIONS.include?(direction.to_s)
        raise InvalidAdjustment, "増やす・減らすのどちらかを選択してください"
      end

      "manual_#{direction}"
    end

    # 手動調整のポイント数の検証（1以上の整数のみ受け付ける。
    # 小数は切り捨てずにエラーにする）
    def adjustment_amount!(points)
      amount = case points
      when Integer then points
      when String then Integer(points, exception: false)
      end
      if amount.nil? || amount < 1
        raise InvalidAdjustment, "ポイント数は1以上の整数で入力してください"
      end

      amount
    end

    # 理由は任意。前後の空白を除き、空なら nil（台帳には残さない）
    def normalize_reason!(reason)
      normalized = reason.to_s.strip.presence
      if normalized && normalized.length > 255
        raise InvalidAdjustment, "理由は255文字以内で入力してください"
      end

      normalized
    end

    # 調整後の残高。減算で残高を割り込む場合はロック後の最新残高で判定して止める
    def adjusted_balance!(customer, kind, amount)
      return customer.point_balance + amount if kind == "manual_increase"

      if amount > customer.point_balance
        raise ExceedsBalance,
              "ポイント残高（#{customer.point_balance}pt）を超える減算はできません"
      end

      customer.point_balance - amount
    end

    # 付与ポイント数（税込金額 × 還元率、切り捨て）。
    # 金額未確定（価格未設定）の注文は0
    def earn_points(order, customer)
      total_amount = order.total_amount
      return 0 if total_amount.nil?

      rate = CustomerRank.info_for(customer)[:point_rate_percent]
      total_amount * rate / 100
    end
  end
end
