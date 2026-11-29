# frozen_string_literal: true

class Stock < ApplicationRecord
  belongs_to :product
  belongs_to :shelf
  has_many :allocations, dependent: :restrict_with_error

  # 引当済み数（引当明細の合計。在庫数そのものは出庫まで減らない）
  def allocated_quantity
    allocations.sum(:quantity)
  end

  # 引当可能数
  def available_quantity
    quantity - allocated_quantity
  end

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :shelf_id, uniqueness: { scope: :product_id }

  # 在庫一覧の検索（商品コード・商品名は部分一致、いずれも任意）
  def self.search(code: nil, name: nil, location_id: nil)
    scope = includes(product: [], shelf: :location)
            .joins(product: [], shelf: :location)
            .order("products.code", "locations.code", "shelves.code")
    scope = scope.where("products.code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("products.name ILIKE ?", "%#{name}%") if name.present?
    scope = scope.where(locations: { id: location_id }) if location_id.present?
    scope
  end
end
