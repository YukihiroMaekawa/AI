# frozen_string_literal: true

module Api
  module V1
    # ポイント失効（point.expired）のペイロード表現。
    # 失効した顧客と失効ポイント数、失効後の残高を持つ。
    class PointExpirySerializer
      def initialize(customer, expired_points)
        @customer = customer
        @expired_points = expired_points
      end

      def as_json
        {
          customer_code: @customer.code,
          customer_name: @customer.name,
          expired_points: @expired_points,
          point_balance: @customer.point_balance
        }
      end
    end
  end
end
