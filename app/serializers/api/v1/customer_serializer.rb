# frozen_string_literal: true

module Api
  module V1
    # 顧客マスターAPIのレスポンス形式（識別子は顧客コード）。
    # ポイント残高は参照のみで、APIから直接変更はできない。
    class CustomerSerializer
      def initialize(customer)
        @customer = customer
      end

      def as_json
        {
          code: @customer.code,
          name: @customer.name,
          address: @customer.address,
          phone: @customer.phone,
          email: @customer.email,
          point_balance: @customer.point_balance
        }
      end
    end
  end
end
