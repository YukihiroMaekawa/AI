# frozen_string_literal: true

# 顧客ポイントの残高増減と台帳記録を一手に担うサービス。
# お金に準ずる値のため、すべての増減で顧客行をロックしてから
# 残高を確認・更新し、台帳（PointTransaction）を同じトランザクションで残す。
# 付与・返還は注文側の処理済み日時と台帳の一意制約で二重実行を防ぐ。
class CustomerPoints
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

    private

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
