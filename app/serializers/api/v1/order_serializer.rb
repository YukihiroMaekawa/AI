# frozen_string_literal: true

module Api
  module V1
    # 注文APIのレスポンス形式（識別子は注文番号、明細は販売用商品CD形式）。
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
          recipient_latitude: @order.recipient_latitude,
          recipient_longitude: @order.recipient_longitude,
          carrier: @order.effective_carrier,
          payment_method: @order.payment_method,
          delivery_time_slot: @order.delivery_time_slot,
          # カード決済の状態（unpaid / paid / failed。カード以外は unpaid のまま）
          payment_status: @order.payment_status,
          paid_amount: @order.paid_amount,
          paid_at: @order.paid_at&.utc&.iso8601,
          # 入金データ（入金済みのみ。未入金は null）
          order_payment: @order.order_payment && {
            payment_method: @order.order_payment.payment_method,
            amount: @order.order_payment.amount,
            received_at: @order.order_payment.received_at.utc.iso8601
          },
          delivery_date: @order.delivery_date&.iso8601,
          # 金額は明細の単価スナップショットから計算する（価格未設定の
          # 明細を含む注文では subtotal / tax_total / total_amount が null）
          subtotal: @order.subtotal,
          tax_breakdown: @order.tax_breakdown,
          tax_total: @order.tax_total,
          discount_total: @order.discount_total,
          point_discount_amount: @order.point_discount_amount,
          total_amount: @order.total_amount,
          lines: @order.order_lines.map do |line|
            { sales_code: line.product_variant.sales_code, product_name: line.product_variant.product_name,
              quantity: line.quantity, unit_price: line.unit_price,
              tax_rate: line.tax_rate, amount: line.amount,
              coupon_code: line.coupon_code,
              coupon_discount_amount: line.coupon_discount_amount }
          end
        }
      end
    end
  end
end
