# frozen_string_literal: true

# キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
# （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
# 返還分は返還日から6か月有効な新規ロットとして戻す
# （元のロットの期限を引き継ぐと、返還時点で既に期限切れの
#  ポイントが戻ってしまうため）。付与取消の未回収分が残っている
# 場合は返還分から先に相殺し、残りだけを残高とロットへ戻す。
class Customers::CustomerPoints
  class Refund
    def self.call(order)
      return if order.used_points.to_i <= 0 || order.points_earned_at.present?

      customer = order.customer
      customer.lock!
      # ロック待ちの間に別処理が返還済みにしていないか、DBの最新値で確認する
      return if Order.where(id: order.id).pick(:points_refunded_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "refunded")

      lots = Lots.new(customer)
      lots.prepare_balance!
      offset = lots.debt_offset(order.used_points)
      credited = order.used_points - offset
      customer.update!(
        point_balance: customer.point_balance + credited,
        point_revocation_debt: customer.point_revocation_debt - offset
      )
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "refunded", points: order.used_points,
        balance_after: customer.point_balance,
        reason: offset.positive? ? "付与取消の未回収分#{offset}ptと相殺" : nil
      )
      if credited.positive?
        lots.grant!(credited, source_kind: "refunded", transaction: transaction)
      end
      order.update_columns(points_refunded_at: Time.current, updated_at: Time.current)
    end
  end
end
