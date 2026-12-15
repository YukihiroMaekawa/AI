# frozen_string_literal: true

# キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
# （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
#
# 返還分は利用時の消費内訳（PointLotConsumption）に沿って元の
# ロットへ戻すため、有効期限は元のまま延びない（注文登録と
# キャンセルの繰り返しで期限を延ばし続けることはできない）。
# 返還時点で元のロットの期限を既に過ぎていた分だけ、返還日から
# PointLot::REFUND_GRACE_DAYS 日有効な猶予ロットとして戻す。
# 消費内訳の無い注文（内訳記録の導入前に利用した注文）は、
# 従来どおり返還日から6か月有効な新規ロットとして戻す。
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
      customer.update!(point_balance: customer.point_balance + order.used_points)
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "refunded", points: order.used_points,
        balance_after: customer.point_balance
      )
      restore_lots!(lots, order, transaction)
      order.update_columns(points_refunded_at: Time.current, updated_at: Time.current)
    end

    # 消費内訳に沿ってロットへ戻す。内訳の合計が利用ポイントに
    # 満たない分（内訳記録の導入前の注文など）は、従来どおり
    # 返還日から6か月有効な新規ロットとして戻す
    def self.restore_lots!(lots, order, transaction)
      consumptions = PointLotConsumption
                     .joins(:point_transaction)
                     .where(point_transactions: { order_id: order.id, kind: "redeemed" })
                     .includes(:point_lot)
                     .to_a
      lots.restore!(consumptions, transaction: transaction)
      uncovered = order.used_points - consumptions.sum(&:points)
      return if uncovered <= 0

      lots.grant!(uncovered, source_kind: "refunded", transaction: transaction)
    end
    private_class_method :restore_lots!
  end
end
