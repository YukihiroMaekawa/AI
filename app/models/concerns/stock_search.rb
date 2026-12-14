# frozen_string_literal: true

# 在庫一覧の検索の責務。一覧画面とCSVエクスポートはここを通し、
# 絞り込み条件と並び順が入口ごとに食い違わないようにする
# （絞り込みキーの正は Stock::FILTER_KEYS）。
module StockSearch
  extend ActiveSupport::Concern

  class_methods do
    # 在庫一覧の検索（商品コード・商品名は部分一致、いずれも任意）
    def search(code: nil, name: nil, location_id: nil, warehouse_id: nil)
      scope = includes(product: [], shelf: { location: :warehouse })
              .joins(product: [], shelf: { location: :warehouse })
              .order("warehouses.code", "products.code", "locations.code", "shelves.code",
                     "stocks.expiry_date ASC NULLS LAST", "stocks.lot_number")
      scope = scope.where("products.code ILIKE ?", "%#{code}%") if code.present?
      scope = scope.where("products.name ILIKE ?", "%#{name}%") if name.present?
      scope = scope.where(locations: { id: location_id }) if location_id.present?
      scope = scope.where(locations: { warehouse_id: warehouse_id }) if warehouse_id.present?
      scope
    end
  end
end
