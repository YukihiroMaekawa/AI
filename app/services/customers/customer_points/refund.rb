# frozen_string_literal: true

# キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
# （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
# 未出荷中の使用ポイント変更で一部返還済み（台帳「返還」が既にある）
# でも、現在の使用ポイント分はここで返す。二重返還の防止は
# points_refunded_at のみで判定する。
# 返還分は返還日から6か月有効な新規ロットとして戻す
# （元のロットの期限を引き継ぐと、返還時点で既に期限切れの
#  ポイントが戻ってしまうため）。
class Customers::CustomerPoints
  class Refund
    def self.call(order)
      return if order.used_points.to_i <= 0 || order.points_earned_at.present?

      customer = order.customer
      customer.lock!
      # ロック待ちの間に別処理が返還済みにしていないか、DBの最新値で確認する
      return if Order.where(id: order.id).pick(:points_refunded_at).present?

      lots = Lots.new(customer)
      lots.prepare_balance!
      customer.update!(point_balance: customer.point_balance + order.used_points)
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "refunded", points: order.used_points,
        balance_after: customer.point_balance
      )
      lots.grant!(order.used_points, source_kind: "refunded", transaction: transaction)
      order.update_columns(points_refunded_at: Time.current, updated_at: Time.current)
    end
  end
end
