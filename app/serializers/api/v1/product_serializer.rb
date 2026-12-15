# frozen_string_literal: true

module Api
  module V1
    # 商品マスターAPIのレスポンス形式（識別子は商品コード）。
    # units_per_box は容積率からの導出値（未設定なら null）。
    class ProductSerializer
      def initialize(product)
        @product = product
      end

      def as_json
        {
          code: @product.code,
          name: @product.name,
          category: @product.category,
          weight_grams: @product.weight_grams,
          packing_type: @product.packing_type,
          mail_delivery: @product.mail_delivery,
          cool_delivery: @product.cool_delivery,
          fragile: @product.fragile,
          hazardous: @product.hazardous,
          volume_rate: @product.volume_rate,
          low_stock_threshold: @product.low_stock_threshold,
          price: @product.price,
          tax_rate: @product.tax_rate,
          default_supplier_code: @product.default_supplier&.code,
          coupon: @product.coupon,
          units_per_box: @product.units_per_box,
          image_url: @product.image_path,
          product_plan_code: @product.product_plan&.code,
          sales_code: @product.sales_code,
          sku: @product.default_variant.sku,
          color: @product.color,
          size: @product.size,
          orderable: @product.orderable_on?
        }
      end
    end
  end
end
