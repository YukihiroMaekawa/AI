# frozen_string_literal: true

# 期限を過ぎたロットの失効。顧客行はここでロックし直す
# （同じトランザクション内での再ロックは冪等）。
# 失効分を残高から引き、台帳へ「失効」を1行残す。失効した
# ポイント数を返す。失効バッチと各操作の遅延失効で共用する。
# 失効があった場合は point.expired を発火する（バッチ・遅延失効の
# どちらでも、失効した事実として通知する）
class Customers::CustomerPoints
  class ExpireOverdue
    def self.call(customer, today: Date.current)
      customer.transaction do
        customer.lock!
        lots = customer.point_lots.overdue(today).fefo.lock.load
        expired_points = lots.sum(&:remaining_points)
        next 0 if expired_points <= 0

        lots.each { |lot| lot.update!(remaining_points: 0) }
        # 残高とロット合計がずれていても残高をマイナスにしない
        deducted = [ expired_points, customer.point_balance ].min
        customer.update!(point_balance: customer.point_balance - deducted)
        PointTransaction.create!(
          customer: customer, kind: "expired", points: expired_points,
          balance_after: customer.point_balance
        )
        Webhooks::Dispatcher.call(
          event: "point.expired",
          data: Api::V1::PointExpirySerializer.new(customer, expired_points).as_json,
          subject_label: Webhooks::Payload.subject_label(customer)
        )
        expired_points
      end
    end
  end
end
