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
end
