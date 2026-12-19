# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の商品マスターAPI。識別子は内部IDではなく商品コード。
    # 商品はコード・名称・企画だけを持ち、商品特性・商品戸籍は
    # variants 配列で受け取る。入力の解決（企画コード・特性の集合置き換え・
    # 仕入先コード）は ProductAttributesResolver が持つ。
    class ProductsController < BaseController
      before_action :set_product, only: %i[show update destroy]

      # GET /api/v1/products
      def index
        products, pagination = paginate(Product.with_variants.ordered)
        render json: { products: products.map { |product| ProductSerializer.new(product).as_json },
                       pagination: pagination }
      end

      # POST /api/v1/products
      def create
        attributes, errors = ProductAttributesResolver.call(product_params)
        return render_unprocessable(errors) if errors.any?

        product = Product.new(attributes)
        return render_unprocessable(model_errors(product)) unless product.save

        render json: ProductSerializer.new(product).as_json, status: :created
      end

      # GET /api/v1/products/:code
      def show
        render json: ProductSerializer.new(@product).as_json
      end

      # PATCH /api/v1/products/:code
      def update
        attributes, errors = ProductAttributesResolver.call(product_params, product: @product)
        return render_unprocessable(errors) if errors.any?

        return render_unprocessable(model_errors(@product)) unless @product.update(attributes.except(:code))

        render json: ProductSerializer.new(@product.reload).as_json
      end

      # DELETE /api/v1/products/:code
      def destroy
        return render_conflict_errors(model_errors(@product)) unless @product.destroy

        render json: ProductSerializer.new(@product).as_json
      end

      private

      def set_product
        @product = Product.with_variants.find_by(code: params[:code])
        return if @product

        render_not_found("商品コード #{params[:code]} の商品が見つかりません")
      end

      def product_params
        params.permit(:code, :name, :product_plan_code,
                      variants: ProductAttributesResolver::PERMITTED_VARIANT_FIELDS)
      end
    end
  end
end
