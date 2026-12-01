# frozen_string_literal: true

class Stock < ApplicationRecord
  include WebhookNotifiable

  belongs_to :product
  belongs_to :shelf
  has_many :allocations, dependent: :restrict_with_error

  # 引当可能数（在庫数 − 引当済み数。引当済み数はカラムで管理する）
  def available_quantity
    quantity - allocated_quantity
  end

  # 引当可能数（マイナスは0に丸める）。引当プランの合計と一覧用集計で共有するルール
  def allocatable_quantity
    [ available_quantity, 0 ].max
  end

  # 指定した倉庫にある在庫（棚→ロケーション経由で絞り込む）
  scope :in_warehouse, ->(warehouse_id) {
    joins(shelf: :location).where(locations: { warehouse_id: warehouse_id })
  }

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :allocated_quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :shelf_id, uniqueness: { scope: :product_id }
  validate :quantity_not_below_allocated

  # 商品単位の集計（product_stocks）を合計に追随させる
  after_save :sync_product_stock
  after_destroy :sync_product_stock

  # 所属する倉庫（棚→ロケーション→倉庫）
  def warehouse
    shelf.location.warehouse
  end

  private

  # Webhook の更新イベントの振り分け（WebhookNotifiable のオーバーライド）。
  # 引当・出庫による内部更新（引当済み数が変わる変更）は業務イベント側で
  # 通知するため、在庫そのものの編集（数量・商品・棚の変更）だけを発火する
  def webhook_update_event
    return if saved_change_to_allocated_quantity?
    return "stock.updated" if saved_change_to_quantity?
    return "stock.updated" if (saved_changes.keys & %w[product_id shelf_id]).any?

    nil
  end

  def quantity_not_below_allocated
    return if quantity.nil? || allocated_quantity.nil?
    return if quantity >= allocated_quantity

    errors.add(:quantity, "は引当済み数（#{allocated_quantity}）以上にしてください")
  end

  def sync_product_stock
    ProductStock.sync_for!(product, shelf.location.warehouse)
  end

  # 在庫一覧の検索（商品コード・商品名は部分一致、いずれも任意）
  def self.search(code: nil, name: nil, location_id: nil, warehouse_id: nil)
    scope = includes(product: [], shelf: { location: :warehouse })
            .joins(product: [], shelf: { location: :warehouse })
            .order("warehouses.code", "products.code", "locations.code", "shelves.code")
    scope = scope.where("products.code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("products.name ILIKE ?", "%#{name}%") if name.present?
    scope = scope.where(locations: { id: location_id }) if location_id.present?
    scope = scope.where(locations: { warehouse_id: warehouse_id }) if warehouse_id.present?
    scope
  end
end
