# frozen_string_literal: true

class Allocation < ApplicationRecord
  belongs_to :order
  belongs_to :stock

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :stock_id, uniqueness: { scope: :order_id }

  # 引当明細の表示順（ロケーションコード・棚コードの若い順）。
  # 在庫・商品も一緒に読み込む。
  scope :ordered, -> {
    includes(stock: [ :product, { shelf: :location } ])
      .joins(stock: { shelf: :location })
      .order("locations.code", "shelves.code")
  }

  # 在庫ごとの合計引当数を1クエリで返す（{ stock_id => 合計数 }）。
  # 在庫一覧などで Stock#allocated_quantity を行ごとに呼ぶ N+1 を避けるための一括取得。
  def self.quantities_by_stock(stock_ids)
    where(stock_id: stock_ids).group(:stock_id).sum(:quantity)
  end

  # 検品用QRコードの内容（注文番号・商品コード・ロケーション・棚・引当ID）
  def qr_payload
    "CHK1:#{order.order_number}:#{stock.product.code}:#{stock.shelf.location.code}:#{stock.shelf.code}:#{id}"
  end
end
