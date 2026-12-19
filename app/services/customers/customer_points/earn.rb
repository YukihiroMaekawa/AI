# frozen_string_literal: true

# 出荷完了時の付与（税込金額 × ランク別還元率、1pt未満切り捨て）。
# 基礎額は注文合計（クーポン割引後・ポイント割引後）で、ポイントで
# 支払った分には付与しない。
# ランクは当該注文を含む累計購入金額で判定する（Customers::CustomerRank 参照）。
# 価格未設定の注文は金額未確定のため付与しない。
# 全箱出荷完了の遷移で1回だけ呼ぶ想定だが、
# 処理済み日時と台帳の一意制約でも二重付与を防ぐ。
# 付与分は付与日から6か月有効なロットになる。返品時の付与取消で
# 未回収分が残っている場合は、付与分から先に相殺し、残りだけを
# 残高とロットへ入れる（台帳の付与ポイント数は相殺前の全額）。
class Customers::CustomerPoints
  class Earn
    def self.call(order)
      customer = order.customer
      lots = Lots.new(customer)
      lots.prepare_balance!
      points = earn_points(order, customer)
      return if points <= 0
      return if Order.where(id: order.id).pick(:points_earned_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "earned")

      offset = lots.debt_offset(points)
      credited = points - offset
      customer.update!(
        point_balance: customer.point_balance + credited,
        point_revocation_debt: customer.point_revocation_debt - offset
      )
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "earned", points: points, balance_after: customer.point_balance,
        reason: offset.positive? ? "付与取消の未回収分#{offset}ptと相殺" : nil
      )
      if credited.positive?
        lots.grant!(credited, source_kind: "earned", transaction: transaction)
      end
      earned_at = Time.current
      changes = {
        "earned_points" => [ order.earned_points, points ],
        "points_earned_at" => [ order.points_earned_at&.iso8601, earned_at.iso8601 ]
      }
      order.update_columns(earned_points: points, points_earned_at: earned_at,
                           updated_at: earned_at)
      order.earned_points = points
      order.points_earned_at = earned_at
      AuditLog.record_change!(subject: order, feature: "orders", changes: changes)
    end

    # 付与ポイント数（ポイント割引後の税込金額 × 還元率、切り捨て）。
    # 金額未確定（価格未設定）の注文は0
    def self.earn_points(order, customer)
      total_amount = order.total_amount
      return 0 if total_amount.nil?

      rate = Customers::CustomerRank.info_for(customer)[:point_rate_percent]
      total_amount * rate / 100
    end
    private_class_method :earn_points
  end
end
