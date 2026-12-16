# frozen_string_literal: true

# 在庫CSVのエクスポート。
# 棚・ロット単位で1行ずつ出し、倉庫・ロケーション・棚はコード、商品特性はSKUで表す。
# 引当可能数は在庫数 − 引当済み数（Stock#available_quantity）。
class Inventory::StockCsvExporter < BaseCsvExporter
  HEADERS = %w[
    warehouse_code location_code shelf_code sku
    lot_number expiry_date
    quantity allocated_quantity available_quantity expired_quantity
  ].freeze

  private

  def rows_for(stock)
    shelf = stock.shelf
    location = shelf.location
    [ [
      location.warehouse.code, location.code, shelf.code, stock.product_variant.sku,
      stock.lot_number, stock.expiry_date&.iso8601,
      stock.quantity, stock.allocated_quantity, stock.available_quantity, stock.expired_quantity
    ] ]
  end
end
