# frozen_string_literal: true

module Api
  module V1
    # 商品マスターAPIのレスポンス形式（識別子は商品コード）。
    # 商品特性と商品戸籍は variants 配列にまとめる。
    class ProductSerializer
      def initialize(product)
        @product = product
      end

      def as_json
        {
          code: @product.code,
          name: @product.name,
          product_plan_code: @product.product_plan&.code,
          sales_type: @product.product_plan&.sales_type,
          ticket_issuance_method: @product.product_plan&.ticket_issuance_method,
          artist_code: @product.product_plan&.artist&.code,
          venue_code: @product.venue&.code,
          orderable: @product.orderable_on?,
          variants: @product.product_variants.map { |variant| variant_json(variant) }
        }
      end

      private

      def variant_json(variant)
        registry = variant.product_registry
        {
          sales_code: variant.sales_code,
          sku: variant.sku,
          color: variant.color,
          size: variant.size,
          ticket_type: variant.ticket_type,
          price: variant.price,
          tax_rate: variant.tax_rate,
          category: registry.category,
          weight_grams: registry.weight_grams,
          packing_type: registry.packing_type,
          packaging_size: registry.packaging_size,
          mail_delivery: registry.mail_delivery,
          cool_delivery: registry.cool_delivery,
          fragile: registry.fragile,
          hazardous: registry.hazardous,
          volume_rate: registry.volume_rate,
          low_stock_threshold: registry.low_stock_threshold,
          default_supplier_code: registry.default_supplier&.code,
          coupon: registry.coupon,
          subscription_delivery: registry.subscription_delivery,
          artist_ticket: registry.artist_ticket,
          units_per_box: registry.units_per_box,
          image_url: variant.image_path,
          orderable: variant.orderable_on?
        }
      end
    end
  end
end
