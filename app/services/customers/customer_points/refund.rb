# frozen_string_literal: true

# キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
# （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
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
      restore_lots!(lots, order, transaction, credited) if credited.positive?
      order.update_columns(points_refunded_at: Time.current, updated_at: Time.current)
    end

    # 消費内訳に沿ってロットへ戻す。未回収分と相殺した分は戻さず、
    # 残高へ入る分（credited）だけを戻す。相殺分は期限の遅い消費分
    # から充てるため、期限の近い消費分から順に credited まで戻す。
    # 内訳の合計が credited に満たない分（内訳記録の導入前の注文
    # など）は、従来どおり返還日から6か月有効な新規ロットとして戻す
    def self.restore_lots!(lots, order, transaction, credited)
      consumptions = PointLotConsumption
                     .joins(:point_transaction)
                     .where(point_transactions: { order_id: order.id, kind: "redeemed" })
                     .includes(:point_lot)
                     .order("point_lot_consumptions.id")
                     .to_a
      restoring = []
      remaining = credited
      consumptions.each do |consumption|
        break if remaining <= 0

        points = [ consumption.points, remaining ].min
        restoring << PointLotConsumption.new(point_lot: consumption.point_lot, points: points)
        remaining -= points
      end
      lots.restore!(restoring, transaction: transaction)
      return if remaining <= 0

      lots.grant!(remaining, source_kind: "refunded", transaction: transaction)
    end
    private_class_method :restore_lots!
  end
end
