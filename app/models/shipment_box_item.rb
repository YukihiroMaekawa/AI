# frozen_string_literal: true

# 箱の中身。引当（allocation）を箱ごとに分割した数量を持つ。
# 1つの引当が容積の都合で複数箱に分かれることもある。
# source_shelf / source_expiry_date は箱割り時点の引当元（元の棚・賞味期限）の
# スナップショットで、返品の在庫戻しで元のロットを特定するために使う。
class ShipmentBoxItem < ApplicationRecord
  belongs_to :shipment_box
  belongs_to :allocation
  belongs_to :source_shelf, class_name: "Shelf"

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
end
