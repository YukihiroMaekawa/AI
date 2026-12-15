# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の商品マスターAPI。識別子は内部IDではなく商品コード。
    # 商品コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 注文・在庫で使用中の商品は削除できず、理由を409で返す。
    class ProductsController < BaseController
      include MasterCrud

      api_master_crud Product, serializer: ProductSerializer,
                               collection_key: :products, label: "商品",
                               permitted: %i[code name category weight_grams packing_type
                                             mail_delivery cool_delivery fragile hazardous
                                             volume_rate low_stock_threshold
                                             default_supplier_code price tax_rate coupon
                                             product_plan_code sales_code color size]

      private

      def master_scope
        Product.with_attached_image.ordered
      end

      # 既定仕入先と商品企画はコードで解決する（任意項目。未指定なら変更なし、
      # null や空文字で未設定に戻せる）。戻り値は [属性, エラー文字列の配列]
      def master_attributes
        attributes = product_params.except(:default_supplier_code, :product_plan_code).to_h
        errors = []
        attributes, errors = resolve_code(attributes, errors, :default_supplier_code,
                                          Supplier, :default_supplier, "仕入先コード")
        resolve_code(attributes, errors, :product_plan_code,
                     ProductPlan, :product_plan, "商品企画コード")
      end

      def product_params
        params.permit(*self.class.master_permitted_attributes)
      end

      # コード指定の関連を解決する（任意項目。未指定なら変更なし、
      # null や空文字で未設定に戻せる）
      def resolve_code(attributes, errors, param_key, model, attribute, label)
        return [ attributes, errors ] unless product_params.key?(param_key)

        code = product_params[param_key].to_s.strip
        return [ attributes.merge(attribute => nil), errors ] if code.blank?

        record = model.find_by(code: code)
        return [ attributes, errors + [ "#{param_key}: #{label}「#{code}」が存在しません" ] ] unless record

        [ attributes.merge(attribute => record), errors ]
      end
    end
  end
end
