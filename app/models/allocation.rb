# frozen_string_literal: true

class Allocation < ApplicationRecord
  belongs_to :order
  belongs_to :stock

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :stock_id, uniqueness: { scope: :order_id }

  # 検品用QRコードの内容（注文番号・商品コード・ロケーション・棚・引当ID）
  def qr_payload
    "CHK1:#{order.order_number}:#{stock.product.code}:#{stock.shelf.location.code}:#{stock.shelf.code}:#{id}"
  end
end
