# frozen_string_literal: true

# 在庫1行の表示用ハッシュ組み立て（在庫一覧用）。
# 引当済み数は stocks のカラムからそのまま読む。
class StockSerializer
  def initialize(stock)
    @stock = stock
  end

  def as_json
    {
      id: @stock.id,
      location_label: @stock.shelf.location.label,
      shelf_code: @stock.shelf.code,
      shelf_name: @stock.shelf.name || "",
      lot_number: @stock.lot_number,
      expiry_date: @stock.expiry_date&.iso8601,
      quantity: @stock.quantity,
      allocated_quantity: @stock.allocated_quantity,
      available_quantity: @stock.available_quantity,
      expired_quantity: @stock.expired_quantity
    }
  end
end
