# frozen_string_literal: true

# 注文登録時のポイント利用（注文保存の直前）。
# 残高不足なら注文にエラーを付けて保存を止める（false を返す）。
# 台帳は注文IDが確定する保存後に RecordRedemption で残す。
# 消費は期限の早いロットから（FEFO）。
class Customers::CustomerPoints
  class Redeem
    def self.call(order)
      return true if order.used_points.to_i <= 0

      customer = order.customer
      customer.lock!
      Customers::CustomerPoints.prepare_balance!(customer)
      if customer.point_balance < order.used_points
        order.errors.add(:used_points, "がポイント残高（#{customer.point_balance}pt）を超えています")
        return false
      end

      Customers::CustomerPoints.consume_lots!(customer, order.used_points)
      customer.update!(point_balance: customer.point_balance - order.used_points)
      order.instance_variable_set(:@point_balance_after_redeem, customer.point_balance)
      true
    end
  end
end
