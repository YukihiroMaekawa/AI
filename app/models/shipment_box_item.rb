# frozen_string_literal: true

# 箱の中身。引当（allocation）を箱ごとに分割した数量を持つ。
# 1つの引当が容積の都合で複数箱に分かれることもある。
class ShipmentBoxItem < ApplicationRecord
  belongs_to :shipment_box
  belongs_to :allocation

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
end
