# frozen_string_literal: true

# 在庫一覧の検索の責務。一覧画面とCSVエクスポートはここを通し、
# 絞り込み条件と並び順が入口ごとに食い違わないようにする
# （絞り込みキーの正は Stock::FILTER_KEYS）。
module StockSearch
  extend ActiveSupport::Concern

  class_methods do
    # 在庫一覧の検索（SKU・販売用商品CD・商品コード・商品名は部分一致）
    def search(code: nil, name: nil, location_id: nil, warehouse_id: nil)
      scope = includes(product_variant: :product, shelf: { location: :warehouse })
              .joins(product_variant: :product, shelf: { location: :warehouse })
              .order("warehouses.code", "product_variants.sku", "locations.code", "shelves.code",
                     "stocks.expiry_date ASC NULLS LAST", "stocks.lot_number")
      if code.present?
        scope = scope.where(
          "product_variants.sku ILIKE :pattern OR product_variants.sales_code ILIKE :pattern "           "OR products.code ILIKE :pattern",
          pattern: "%#{code}%"
        )
      end
      scope = scope.where("products.name ILIKE ?", "%#{name}%") if name.present?
      scope = scope.where(locations: { id: location_id }) if location_id.present?
      scope = scope.where(locations: { warehouse_id: warehouse_id }) if warehouse_id.present?
      scope
    end
  end
end
