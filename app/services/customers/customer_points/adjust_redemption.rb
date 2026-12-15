# frozen_string_literal: true

# 未出荷注文の使用ポイント変更に伴う差分精算。
# 増えた分は残高から追加で引き（FEFO消費、台帳「利用」）、
# 減った分は残高へ戻す（返還日から6か月有効な新規ロット、台帳「返還」）。
# 付与取消の未回収分がある場合は、キャンセル返還と同様に減った分から
# 先に相殺し、残りだけを残高とロットへ戻す。
# 変更可否（未出荷のみ・上限）は OrderPointHandling の検証が正で、
# ここでは期限切れの遅延失効後の実残高で不足を最終確認する。
# 不足する場合は注文にエラーを付けて false を返す（保存を止める）。
class Customers::CustomerPoints
  class AdjustRedemption
    def self.call(order, from:, to:)
      difference = to.to_i - from.to_i
      return true if difference.zero?

      customer = order.customer
      # Lots の前提（顧客行ロック＋トランザクション内）を満たすため、
      # 保存のトランザクションの内側でも外側でも同じ形で呼べるようにする
      customer.transaction do
        lots = Lots.new(customer)
        lots.prepare_balance!
        if difference.positive?
          redeem_more(order, customer, lots, difference, from)
        else
          refund_difference(order, customer, lots, -difference)
          true
        end
      end
    end

    def self.redeem_more(order, customer, lots, points, from)
      if customer.point_balance < points
        available = customer.point_balance + from.to_i
        order.errors.add(:used_points,
                         "がポイント残高（利用可能 #{available}pt）を超えています")
        return false
      end

      lots.consume!(points)
      customer.update!(point_balance: customer.point_balance - points)
      record(order, customer, kind: "redeemed", points: points)
      true
    end
    private_class_method :redeem_more

    def self.refund_difference(order, customer, lots, points)
      offset = lots.debt_offset(points)
      credited = points - offset
      customer.update!(
        point_balance: customer.point_balance + credited,
        point_revocation_debt: customer.point_revocation_debt - offset
      )
      transaction = record(
        order, customer, kind: "refunded", points: points,
        reason: offset.positive? ? "付与取消の未回収分#{offset}ptと相殺" : nil
      )
      lots.grant!(credited, source_kind: "refunded", transaction: transaction) if credited.positive?
    end
    private_class_method :refund_difference

    def self.record(order, customer, kind:, points:, reason: nil)
      PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: kind, points: points, balance_after: customer.point_balance,
        reason: reason
      )
    end
    private_class_method :record
  end
end
