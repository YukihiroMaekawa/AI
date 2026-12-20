# frozen_string_literal: true

module Api
  module V1
    # 商品APIの入力（商品コード・名称・企画コード・variants 配列）を
    # Product へ渡せる属性ハッシュへ解決する。
    # 商品はコード・名称・企画だけを持ち、商品特性・商品戸籍は
    # variants 配列で受け取る。更新で variants を送ると特性の集合を
    # 置き換え（販売用商品CDまたはSKUで既存特性に一致させ、一致しなかった
    # 既存特性は _destroy にする）、省略すると特性は変更しない。
    # 戻り値は [解決済み属性, エラー文字列の配列]。
    class ProductAttributesResolver
      # 商品特性・商品戸籍の項目リストの正は Products::ProductFields
      # （商品CSV・画面フォームと共用）。戸籍の項目は variants の中では
      # フラットに受け取る
      VARIANT_FIELDS = Products::ProductFields::VARIANT_FIELDS
      REGISTRY_FIELDS = Products::ProductFields::REGISTRY_FIELDS
      # variants 1件で受け取る項目の全て。既定仕入先はコードで受け取り、
      # 解決して戸籍の default_supplier へ入れる。
      PERMITTED_VARIANT_FIELDS = (VARIANT_FIELDS + REGISTRY_FIELDS +
                                  [ Products::ProductFields::DEFAULT_SUPPLIER_CODE_FIELD ]).freeze

      def self.call(product_params, product: nil)
        new(product_params, product: product).call
      end

      def initialize(product_params, product: nil)
        @product_params = product_params
        @product = product
      end

      def call
        attributes = @product_params.except(:product_plan_code, :venue_code, :variants).to_h
        attributes, errors = resolve_plan(attributes)
        attributes, venue_errors = resolve_venue(attributes)
        errors += venue_errors
        return [ attributes, errors ] unless @product_params.key?(:variants)

        variants, variant_errors = resolved_variants
        [ attributes.merge(product_variants_attributes: variants), errors + variant_errors ]
      end

      private

      def resolve_plan(attributes)
        return [ attributes, [] ] unless @product_params.key?(:product_plan_code)
        if @product_params[:product_plan_code].to_s.strip.blank?
          return [ attributes.merge(product_plan: nil), [] ]
        end

        record, errors = MasterCodeResolver.call(
          ProductPlan, @product_params[:product_plan_code],
          param_key: :product_plan_code, label: "商品企画コード"
        )
        return [ attributes, errors ] if errors.any?

        [ attributes.merge(product_plan: record), [] ]
      end

      def resolve_venue(attributes)
        return [ attributes, [] ] unless @product_params.key?(:venue_code)
        return [ attributes.merge(venue: nil), [] ] if @product_params[:venue_code].to_s.strip.blank?

        record, errors = MasterCodeResolver.call(
          Venue, @product_params[:venue_code],
          param_key: :venue_code, label: "会場コード"
        )
        return [ attributes, errors ] if errors.any?

        [ attributes.merge(venue: record), [] ]
      end

      def resolved_variants
        errors = []
        matched_ids = []
        variants = Array(@product_params[:variants]).each_with_index.map do |raw, index|
          variant, variant_errors = resolved_variant(raw.to_h, index)
          errors += variant_errors
          matched_ids << variant[:id] if variant[:id]
          variant
        end
        variants += destroyed_variants(matched_ids)
        [ variants, errors ]
      end

      def resolved_variant(raw, index)
        existing = existing_variant(raw)
        supplier, errors = resolve_supplier(raw, index)
        registry = raw.slice(*REGISTRY_FIELDS.map(&:to_s)).symbolize_keys
        registry[:id] = existing.product_registry.id if existing
        registry[:default_supplier] = supplier if raw.key?("default_supplier_code")
        variant = raw.slice(*VARIANT_FIELDS.map(&:to_s)).symbolize_keys
        variant[:id] = existing.id if existing
        variant[:product_registry_attributes] = registry
        [ variant, errors ]
      end

      def existing_variant(raw)
        return nil unless @product

        @product.product_variants.find do |variant|
          variant.sales_code == raw["sales_code"].to_s.strip ||
            variant.sku == raw["sku"].to_s.strip
        end
      end

      def destroyed_variants(matched_ids)
        return [] unless @product

        @product.product_variants.reject { |variant| matched_ids.include?(variant.id) }
                .map { |variant| { id: variant.id, _destroy: true } }
      end

      def resolve_supplier(raw, index)
        return [ nil, [] ] unless raw.key?("default_supplier_code")
        return [ nil, [] ] if raw["default_supplier_code"].to_s.strip.blank?

        MasterCodeResolver.call(Supplier, raw["default_supplier_code"],
                                param_key: "variants[#{index}].default_supplier_code",
                                label: "仕入先コード")
      end
    end
  end
end
