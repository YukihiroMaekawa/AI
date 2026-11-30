# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の商品マスターAPI。識別子は内部IDではなく商品コード。
    # 商品コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    class ProductsController < BaseController
      before_action :set_product, only: %i[show update destroy]

      # GET /api/v1/products
      def index
        products, pagination = paginate_scope(Product.ordered)
        render json: { products: products.map { |product| product_json(product) },
                       pagination: pagination }
      end

      # POST /api/v1/products
      def create
        product = Product.new(product_params)
        if product.save
          render json: product_json(product), status: :created
        else
          render_unprocessable(model_errors(product))
        end
      end

      # GET /api/v1/products/:code
      def show
        render json: product_json(@product)
      end

      # PATCH /api/v1/products/:code
      # 送られた項目だけを更新する。商品コードは変更不可（ボディの値は無視する）。
      def update
        if @product.update(product_params.except(:code))
          render json: product_json(@product)
        else
          render_unprocessable(model_errors(@product))
        end
      end

      # DELETE /api/v1/products/:code
      # 物理削除。注文・在庫で使用中の商品はモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        if @product.destroy
          render json: product_json(@product)
        else
          render json: { errors: model_errors(@product) }, status: :conflict
        end
      end

      private

      def set_product
        @product = Product.find_by(code: params[:code])
        return if @product

        render json: { errors: [ "商品コード #{params[:code]} の商品が見つかりません" ] },
               status: :not_found
      end

      def product_params
        params.permit(:code, :name, :category, :weight_grams, :packing_type,
                      :mail_delivery, :cool_delivery, :volume_rate)
      end

      def product_json(product)
        {
          code: product.code,
          name: product.name,
          category: product.category,
          weight_grams: product.weight_grams,
          packing_type: product.packing_type,
          mail_delivery: product.mail_delivery,
          cool_delivery: product.cool_delivery,
          volume_rate: product.volume_rate,
          units_per_box: product.units_per_box
        }
      end
    end
  end
end
