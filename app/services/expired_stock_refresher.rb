# frozen_string_literal: true

# 期限切れ数の再計算。賞味期限を過ぎたロットの残数（在庫数）を
# 期限切れ数として stocks.expired_quantity に記録する。
# 在庫自体は減らさない（廃棄は在庫画面から StockDisposer で行う）。
# 何度実行しても同じ結果になる（冪等）よう、現在の値と違う行だけを更新する。
# ExpiredStockJob から1日1回起動する。
class ExpiredStockRefresher
  def self.refresh!(today: Date.current)
    new(today: today).refresh!
  end

  def initialize(today: Date.current)
    @today = today
  end

  def refresh!
    Stock.transaction do
      expired_stocks.find_each do |stock|
        next if stock.expired_quantity == stock.quantity

        stock.update!(expired_quantity: stock.quantity)
      end
      not_expired_stocks.where.not(expired_quantity: 0)
                        .update_all(expired_quantity: 0)
    end
  end

  private

  # 期限切れのロット（期限があり、今日より前）
  def expired_stocks
    Stock.where("expiry_date < ?", @today)
  end

  # 期限切れでないロット（期限なし、または期限が今日以降）
  def not_expired_stocks
    Stock.where("expiry_date IS NULL OR expiry_date >= ?", @today)
  end
end
