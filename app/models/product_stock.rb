# frozen_string_literal: true

# 商品×倉庫単位の在庫集計（総在庫・総引当済み）。
# 真実は stocks（商品×ロケ棚）側にあり、このレコードは Stock の保存・削除の
# たびに sync_for! で合計へ追随する。画面から直接編集はしない。
class ProductStock < ApplicationRecord
  belongs_to :product
  belongs_to :warehouse

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :allocated_quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # 引当可能数（総在庫 − 総引当済み）
  def available_quantity
    quantity - allocated_quantity
  end

  # その倉庫にある棚別在庫の合計に合わせて集計し直す
  def self.sync_for!(product, warehouse)
    record = find_or_initialize_by(product: product, warehouse: warehouse)
    stocks = product.stocks.joins(shelf: :location).where(locations: { warehouse_id: warehouse.id })
    record.quantity = stocks.sum(:quantity)
    record.allocated_quantity = stocks.sum(:allocated_quantity)
    record.save!
    record
  end
end
