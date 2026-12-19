# frozen_string_literal: true

# キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
# （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
# 未出荷中の使用ポイント変更で一部返還済み（台帳「返還」が既にある）
# でも、現在の使用ポイント分はここで返す。二重返還の防止は
# points_refunded_at のみで判定する。
#
# 付与取消の未回収分が残っている場合は返還分から先に相殺し、
# 残りだけを残高とロットへ戻す。戻す分は利用時の消費内訳
# （PointLotConsumption）に沿って元のロットへ戻すため、有効期限は
# 元のまま延びない（注文登録とキャンセルの繰り返しで期限を
# 延ばし続けることはできない）。返還時点で元のロットの期限を
# 既に過ぎていた分だけ、返還日から PointLot::REFUND_GRACE_DAYS 日
# 有効な猶予ロットとして戻す。消費内訳の無い注文（内訳記録の
# 導入前に利用した注文）は、従来どおり返還日から6か月有効な
# 新規ロットとして戻す。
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
      lots.restore_for_order!(order, transaction: transaction, credited: credited)
      refunded_at = Time.current
      changes = { "points_refunded_at" => [ order.points_refunded_at&.iso8601, refunded_at.iso8601 ] }
      order.update_columns(points_refunded_at: refunded_at, updated_at: refunded_at)
      AuditLog.record_change!(subject: order, feature: "orders", changes: changes)
    end
  end
end
