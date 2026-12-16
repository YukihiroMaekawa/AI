# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の商品マスターAPI。識別子は内部IDではなく商品コード。
    # 商品はコード・名称・企画だけを持ち、商品特性・商品戸籍は
    # variants 配列で受け取る。更新で variants を送ると特性の集合を
    # 置き換え（販売用商品CDまたはSKUで既存特性に一致させる）、
    # 省略すると特性は変更しない。
    class ProductsController < BaseController
      VARIANT_FIELDS = %i[sales_code sku color size price tax_rate category
                          weight_grams packing_type mail_delivery cool_delivery
                          fragile hazardous volume_rate low_stock_threshold
                          default_supplier_code coupon].freeze
      REGISTRY_FIELDS = %i[category weight_grams packing_type mail_delivery
                           cool_delivery fragile hazardous volume_rate
                           low_stock_threshold coupon].freeze

      before_action :set_product, only: %i[show update destroy]

      # GET /api/v1/products
      def index
        products, pagination = paginate(Product.with_variants.ordered)
        render json: { products: products.map { |product| ProductSerializer.new(product).as_json },
                       pagination: pagination }
      end

      # POST /api/v1/products
      def create
        attributes, errors = resolved_attributes
        return render_unprocessable(errors) if errors.any?

        product = Product.new(attributes)
        if product.save
          render json: ProductSerializer.new(product).as_json, status: :created
        else
          render_unprocessable(model_errors(product))
        end
      end

      # GET /api/v1/products/:code
      def show
        render json: ProductSerializer.new(@product).as_json
      end

      # PATCH /api/v1/products/:code
      def update
        attributes, errors = resolved_attributes
        return render_unprocessable(errors) if errors.any?

        if @product.update(attributes.except(:code))
          render json: ProductSerializer.new(@product.reload).as_json
        else
          render_unprocessable(model_errors(@product))
        end
      end

      # DELETE /api/v1/products/:code
      def destroy
        if @product.destroy
          render json: ProductSerializer.new(@product).as_json
        else
          render_conflict_errors(model_errors(@product))
        end
      end

      private

      def set_product
        @product = Product.with_variants.find_by(code: params[:code])
        return if @product

        render_not_found("商品コード #{params[:code]} の商品が見つかりません")
      end

      def product_params
        params.permit(:code, :name, :product_plan_code, variants: VARIANT_FIELDS)
      end

      def resolved_attributes
        attributes = product_params.except(:product_plan_code, :variants).to_h
        errors = []
        attributes, errors = resolve_plan(attributes, errors)
        return [ attributes, errors ] unless product_params.key?(:variants)

        variants, variant_errors = resolved_variants
        [ attributes.merge(product_variants_attributes: variants), errors + variant_errors ]
      end

      def resolve_plan(attributes, errors)
        return [ attributes, errors ] unless product_params.key?(:product_plan_code)
        if product_params[:product_plan_code].to_s.strip.blank?
          return [ attributes.merge(product_plan: nil), errors ]
        end

        record, resolve_errors = resolve_master_by_code(
          ProductPlan, product_params[:product_plan_code],
          param_key: :product_plan_code, label: "商品企画コード"
        )
        return [ attributes, errors + resolve_errors ] if resolve_errors.any?

        [ attributes.merge(product_plan: record), errors ]
      end

      def resolved_variants
        errors = []
        matched_ids = []
        variants = Array(product_params[:variants]).each_with_index.map do |raw, index|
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
        registry[:id] = existing.registry.id if existing
        registry[:default_supplier] = supplier if raw.key?("default_supplier_code")
        variant = raw.slice("sales_code", "sku", "color", "size", "price", "tax_rate")
                     .symbolize_keys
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

        resolve_master_by_code(Supplier, raw["default_supplier_code"],
                               param_key: "variants[#{index}].default_supplier_code",
                               label: "仕入先コード")
      end
    end
  end
end
