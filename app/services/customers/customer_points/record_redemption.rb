# frozen_string_literal: true

# ポイント利用の台帳記録（注文保存後）。
# 残高は Redeem で減算済みのため、ここでは台帳行だけを残す。
class Customers::CustomerPoints
  class RecordRedemption
    def self.call(order)
      return if order.used_points.to_i <= 0
      return if PointTransaction.exists?(order_id: order.id, kind: "redeemed")

      balance_after = order.instance_variable_get(:@point_balance_after_redeem)
      balance_after = order.customer.reload.point_balance if balance_after.nil?
      PointTransaction.create!(
        customer: order.customer, order: order, order_number: order.order_number,
        kind: "redeemed", points: order.used_points, balance_after: balance_after
      )
    end
  end
end
