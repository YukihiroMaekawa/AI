# frozen_string_literal: true

class Stock < ApplicationRecord
  belongs_to :product
  belongs_to :shelf

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :shelf_id, uniqueness: { scope: :product_id }
end
