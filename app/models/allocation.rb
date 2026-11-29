# frozen_string_literal: true

class Allocation < ApplicationRecord
  belongs_to :order
  belongs_to :stock

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :stock_id, uniqueness: { scope: :order_id }
end
