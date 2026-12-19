# frozen_string_literal: true

# 棚卸しの開始。対象倉庫の在庫（数量0のロットも含む）を明細へ
# スナップショットする。この時点では在庫には触らない。
# 開始後に増えた在庫行は対象に含まれない（次の棚卸しで数える）。
class Inventory::Stocktaking::Start
  def self.call(warehouse:)
    Stocktaking.transaction do
      stocktaking = Stocktaking.create!(warehouse: warehouse)
      stocks_in(warehouse).each do |stock|
        stocktaking.stocktaking_lines.create!(line_attributes(stock))
      end
      stocktaking
    end
  end

  def self.stocks_in(warehouse)
    Stock.in_warehouse(warehouse.id)
         .includes(product_variant: :product, shelf: :location)
         .joins(shelf: :location)
         .order("locations.code", "shelves.code", :lot_number, :id)
  end
  private_class_method :stocks_in

  def self.line_attributes(stock)
    variant = stock.product_variant
    {
      stock: stock,
      product_variant: variant,
      shelf: stock.shelf,
      sku: variant.sku,
      product_label: variant.sku_label,
      shelf_label: stock.shelf.full_label,
      lot_number: stock.lot_number,
      expiry_date: stock.expiry_date,
      book_quantity: stock.quantity,
      allocated_quantity: stock.allocated_quantity
    }
  end
  private_class_method :line_attributes
end
