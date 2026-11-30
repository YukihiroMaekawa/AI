# frozen_string_literal: true

module Api
  module V1
    # 引当APIのレスポンス形式。注文の表現（OrderSerializer）に、
    # 引当先の倉庫コードと引当結果（商品・ロケーション・棚はコード形式）を加える。
    class AllocationSerializer
      def initialize(order)
        @order = order
      end

      def as_json
        OrderSerializer.new(@order).as_json.merge(
          warehouse_code: @order.warehouse&.code,
          allocations: allocations
        )
      end

      private

      # 引当結果（ロケーションコード・棚コードの若い順）
      def allocations
        @order.allocations.ordered.map do |alloc|
          { product_code: alloc.stock.product.code, quantity: alloc.quantity,
            location_code: alloc.stock.shelf.location.code,
            shelf_code: alloc.stock.shelf.code }
        end
      end
    end
  end
end
