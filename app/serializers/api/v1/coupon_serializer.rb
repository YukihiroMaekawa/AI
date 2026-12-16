# frozen_string_literal: true

module Api
  module V1
    # クーポンのWebhookペイロード形式（識別子はクーポン番号・各コード）。
    # 対象顧客は顧客コードだけを持ち、個人情報は含めない。
    class CouponSerializer
      def initialize(coupon)
        @coupon = coupon
      end

      def as_json
        {
          code: @coupon.code,
          name: @coupon.name,
          discount_type: @coupon.discount_type,
          discount_value: @coupon.discount_value,
          starts_on: @coupon.starts_on&.iso8601,
          ends_on: @coupon.ends_on&.iso8601,
          all_customers: @coupon.all_customers,
          customer_codes: @coupon.customers.map(&:code),
          sales_codes: @coupon.product_variants.map(&:sales_code),
          usage_count: @coupon.usage_count
        }
      end
    end
  end
end
