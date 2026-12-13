# frozen_string_literal: true

module Api
  module V1
    # 注文APIのレスポンス形式（識別子は注文番号、明細は商品コード形式）。
    # 画面用の OrderSerializer（ラベル形式）とは別に、API の契約として独立させる。
    class OrderSerializer
      def initialize(order)
        @order = order
      end

      def as_json
        {
          order_number: @order.order_number,
          status: @order.status,
          customer_code: @order.customer&.code,
          customer_name: @order.customer&.name,
          used_points: @order.used_points,
          earned_points: @order.earned_points,
          recipient_name: @order.recipient_name,
          recipient_address: @order.recipient_address,
          recipient_phone: @order.recipient_phone,
          carrier: @order.effective_carrier,
          delivery_date: @order.delivery_date&.iso8601,
          lines: @order.order_lines.map do |line|
            { product_code: line.product.code, product_name: line.product.name,
              quantity: line.quantity }
          end
        }
      end
    end
  end
end
