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
      location_label: "#{@stock.shelf.location.code} #{@stock.shelf.location.name}",
      shelf_code: @stock.shelf.code,
      shelf_name: @stock.shelf.name || "",
      quantity: @stock.quantity,
      allocated_quantity: @stock.allocated_quantity,
      available_quantity: @stock.available_quantity
    }
  end
end
