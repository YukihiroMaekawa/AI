# frozen_string_literal: true

module Api
  module V1
    # 仕入先マスターAPIのレスポンス形式（識別子は仕入先コード）。
    class SupplierSerializer
      def initialize(supplier)
        @supplier = supplier
      end

      def as_json
        {
          code: @supplier.code,
          name: @supplier.name,
          address: @supplier.address,
          usdt_payment_address: @supplier.usdt_payment_address,
          solana_payment_address: @supplier.solana_payment_address,
          ethereum_payment_address: @supplier.ethereum_payment_address
        }
      end
    end
  end
end
