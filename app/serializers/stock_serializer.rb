# frozen_string_literal: true

# 在庫1行の表示用ハッシュ組み立て（在庫一覧用）。
# allocated_quantity は呼び出し側が一括取得した値を渡す（N+1回避）。
class StockSerializer
  def initialize(stock, allocated_quantity:)
    @stock = stock
    @allocated_quantity = allocated_quantity
  end

  def as_json
    {
      id: @stock.id,
      location_label: "#{@stock.shelf.location.code} #{@stock.shelf.location.name}",
      shelf_code: @stock.shelf.code,
      shelf_name: @stock.shelf.name || "",
      quantity: @stock.quantity,
      allocated_quantity: @allocated_quantity,
      available_quantity: @stock.quantity - @allocated_quantity
    }
  end
end
