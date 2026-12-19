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
          closing_day: @supplier.closing_day,
          payment_destinations: @supplier.payment_destinations.ordered.map do |destination|
            { currency: destination.currency, address: destination.address }
          end
        }
      end
    end
  end
end
