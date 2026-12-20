# frozen_string_literal: true

# 商品特性・商品戸籍の項目リストの正（SSoT）。
# 商品CSVの列、商品APIの variants 項目、商品マスター画面のフォーム
# permit は、すべてここから導く。項目を増減するときはここだけを直す
# （各経路固有の項目——画面の id・画像など——は各経路側で足す）。
module Products::ProductFields
  # 商品特性自身の項目
  VARIANT_FIELDS = %i[sales_code sku color size ticket_type price tax_rate].freeze

  # 既定仕入先をコードで受け取る項目（商品CSV・商品API）。
  # 戸籍の属性（default_supplier）とは別に、コードで解決して入れる
  DEFAULT_SUPPLIER_CODE_FIELD = :default_supplier_code

  # 商品戸籍の項目（商品CSVの列順。既定仕入先コードは coupon の前）。
  # 戸籍の属性リストはここから既定仕入先コードを除いて導く
  REGISTRY_CSV_FIELDS = %i[category weight_grams packing_type packaging_size mail_delivery
                           cool_delivery hazardous fragile volume_rate
                           low_stock_threshold default_supplier_code coupon
                           subscription_delivery artist_ticket].freeze
  REGISTRY_FIELDS = (REGISTRY_CSV_FIELDS - [ DEFAULT_SUPPLIER_CODE_FIELD ]).freeze

  # 商品CSVの列定義（1行＝商品特性1件）。
  # 商品・商品企画の列のあとに特性・戸籍の項目を並べる
  CSV_HEADERS = (%i[product_code product_name product_plan_code product_plan_name artist_code
                    sales_type ticket_issuance_method sales_start_on sales_end_on venue_code] +
                 VARIANT_FIELDS + REGISTRY_CSV_FIELDS).map(&:to_s).freeze
end
