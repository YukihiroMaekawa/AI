# frozen_string_literal: true

# SKU×倉庫単位の在庫集計（総在庫・総引当済み）。
# 真実は stocks（SKU×ロケ棚）側にあり、このレコードは Stock の保存・削除の
# たびに sync_for! で合計へ追随する。画面から直接編集はしない。
class ProductVariantStock < ApplicationRecord
  belongs_to :product_variant
  belongs_to :warehouse

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :allocated_quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # 引当可能数（総在庫 − 総引当済み）
  def available_quantity
    quantity - allocated_quantity
  end

  # その倉庫にある棚別在庫の合計に合わせて集計し直す。
  # 同時更新で集計がずれないよう、合計を数える前に集計行をロックする
  # （ロック待ちの間に相手がコミットした分も、ロック取得後の合計に
  # 含まれる。相手の在庫変更が未コミットなら、相手側の sync が
  # ロック取得後に数え直すため、最後に書く側が正しい合計になる）。
  # 集計行がまだ無い場合の同時作成は一意制約で競合するため、
  # セーブポイントで受けて既存行を引き直す
  def self.sync_for!(product_variant, warehouse)
    transaction do
      record = lock.find_by(product_variant_id: product_variant.id, warehouse_id: warehouse.id) ||
               create_record!(product_variant, warehouse)
      stocks = Stock.where(product_variant_id: product_variant.id).in_warehouse(warehouse.id)
      record.update!(quantity: stocks.sum(:quantity),
                     allocated_quantity: stocks.sum(:allocated_quantity))
      record
    end
  end

  def self.create_record!(product_variant, warehouse)
    transaction(requires_new: true) do
      create!(product_variant_id: product_variant.id, warehouse_id: warehouse.id,
              quantity: 0, allocated_quantity: 0)
    end
  rescue ActiveRecord::RecordNotUnique
    lock.find_by!(product_variant_id: product_variant.id, warehouse_id: warehouse.id)
  end
  private_class_method :create_record!
end
