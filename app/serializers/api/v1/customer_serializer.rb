# frozen_string_literal: true

module Api
  module V1
    # 顧客マスターAPIのレスポンス形式（識別子は顧客コード）。
    # ポイント残高とランクは参照のみで、APIから直接変更はできない。
    class CustomerSerializer
      # rank_info は一覧表示でまとめて求めたランク情報（省略時は1件ずつ求める）
      def initialize(customer, rank_info: nil)
        @customer = customer
        @rank_info = rank_info
      end

      def as_json
        rank_info = @rank_info || Customers::CustomerRank.info_for(@customer)
        {
          code: @customer.code,
          name: @customer.name,
          address: @customer.address,
          phone: @customer.phone,
          email: @customer.email,
          point_balance: @customer.point_balance,
          point_revocation_debt: @customer.point_revocation_debt,
          rank: rank_info[:rank],
          point_rate_percent: rank_info[:point_rate_percent],
          cumulative_purchase_amount: rank_info[:cumulative_purchase_amount]
        }
      end
    end
  end
end
