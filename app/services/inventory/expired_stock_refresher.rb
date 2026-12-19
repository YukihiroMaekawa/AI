# frozen_string_literal: true

# 期限切れ数の再計算。賞味期限を過ぎたロットの残数（在庫数）を
# 期限切れ数として stocks.expired_quantity に記録する。
# 在庫自体は減らさない（廃棄は在庫画面から Inventory::StockDisposer で行う）。
# 何度実行しても同じ結果になる（冪等）よう、現在の値と違う行だけを更新する。
# ExpiredStockJob から1日1回起動する。
class Inventory::ExpiredStockRefresher
  def self.call(today: Date.current)
    new(today: today).call
  end

  def initialize(today: Date.current)
    @today = today
  end

  def call
    Stock.transaction do
      Stock.expired(@today).find_each do |stock|
        next if stock.expired_quantity == stock.quantity

        stock.update!(expired_quantity: stock.quantity)
      end
      Stock.not_expired(@today).where.not(expired_quantity: 0).find_each do |stock|
        stock.update!(expired_quantity: 0)
      end
    end
  end
end
