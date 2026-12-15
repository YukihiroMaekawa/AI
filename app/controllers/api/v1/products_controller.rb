# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の商品マスターAPI。識別子は内部IDではなく商品コード。
    # 商品コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    class ProductsController < BaseController
      before_action :set_product, only: %i[show update destroy]

      # GET /api/v1/products
      def index
        products, pagination = paginate(Product.with_attached_image.ordered)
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
      # 送られた項目だけを更新する。商品コードは変更不可（ボディの値は無視する）。
      def update
        attributes, errors = resolved_attributes
        return render_unprocessable(errors) if errors.any?

        if @product.update(attributes.except(:code))
          render json: ProductSerializer.new(@product).as_json
        else
          render_unprocessable(model_errors(@product))
        end
      end

      # DELETE /api/v1/products/:code
      # 物理削除。注文・在庫で使用中の商品はモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        if @product.destroy
          render json: ProductSerializer.new(@product).as_json
        else
          render_conflict_errors(model_errors(@product))
        end
      end

      private

      def set_product
        @product = Product.find_by(code: params[:code])
        return if @product

        render_not_found("商品コード #{params[:code]} の商品が見つかりません")
      end

      def product_params
        params.permit(:code, :name, :category, :weight_grams, :packing_type,
                      :mail_delivery, :cool_delivery, :fragile, :hazardous, :volume_rate,
                      :low_stock_threshold, :default_supplier_code, :price, :tax_rate, :coupon,
                      :product_plan_code, :sales_code, :color, :size)
      end

      # 既定仕入先は仕入先コードで解決する（任意項目。未指定なら変更なし、
      # null や空文字で未設定に戻せる）。戻り値は [属性, エラー文字列の配列]
      def resolved_attributes
        attributes = product_params.except(:default_supplier_code, :product_plan_code).to_h
        errors = []
        attributes, errors = resolve_code(attributes, errors, :default_supplier_code,
                                          Supplier, :default_supplier, "仕入先コード")
        resolve_code(attributes, errors, :product_plan_code,
                     ProductPlan, :product_plan, "商品企画コード")
      end

      # コード指定の関連を解決する（任意項目。未指定なら変更なし、
      # null や空文字で未設定に戻せる）
      def resolve_code(attributes, errors, param_key, model, attribute, label)
        return [ attributes, errors ] unless product_params.key?(param_key)

        return [ attributes.merge(attribute => nil), errors ] if product_params[param_key].to_s.strip.blank?

        record, resolve_errors = resolve_master_by_code(model, product_params[param_key],
                                                        param_key: param_key, label: label)
        return [ attributes, errors + resolve_errors ] if resolve_errors.any?

        [ attributes.merge(attribute => record), errors ]
      end
    end
  end
end
