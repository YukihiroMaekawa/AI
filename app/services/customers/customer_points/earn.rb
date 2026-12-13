# frozen_string_literal: true

# 出荷完了時の付与（税込金額 × ランク別還元率、1pt未満切り捨て）。
# ランクは当該注文を含む累計購入金額で判定する（Customers::CustomerRank 参照）。
# 価格未設定の注文は金額未確定のため付与しない。
# 全箱出荷完了の遷移で1回だけ呼ぶ想定だが、
# 処理済み日時と台帳の一意制約でも二重付与を防ぐ。
# 付与分は付与日から6か月有効なロットになる。
class Customers::CustomerPoints
  class Earn
    def self.call(order)
      customer = order.customer
      customer.lock!
      Customers::CustomerPoints.prepare_balance!(customer)
      points = earn_points(order, customer)
      return if points <= 0
      return if Order.where(id: order.id).pick(:points_earned_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "earned")

      customer.update!(point_balance: customer.point_balance + points)
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "earned", points: points, balance_after: customer.point_balance
      )
      Customers::CustomerPoints.grant_lot!(customer, points, source_kind: "earned",
                                 transaction: transaction)
      order.update_columns(earned_points: points, points_earned_at: Time.current,
                           updated_at: Time.current)
      order.earned_points = points
      order.points_earned_at = Time.current
    end

    # 付与ポイント数（税込金額 × 還元率、切り捨て）。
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
