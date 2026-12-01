# frozen_string_literal: true

# 在庫CSVのエクスポート。
# 棚単位で1行ずつ出し、倉庫・ロケーション・棚・商品はコードで表す。
# 引当可能数は在庫数 − 引当済み数（Stock#available_quantity）。
class StockCsvExporter < BaseCsvExporter
  HEADERS = %w[
    warehouse_code location_code shelf_code product_code
    quantity allocated_quantity available_quantity
  ].freeze

  private

  def rows_for(stock)
    shelf = stock.shelf
    location = shelf.location
    [ [
      location.warehouse.code, location.code, shelf.code, stock.product.code,
      stock.quantity, stock.allocated_quantity, stock.available_quantity
    ] ]
  end
end
