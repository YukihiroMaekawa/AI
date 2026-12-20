# frozen_string_literal: true

# 箱割り時に設定から追加された同梱物。在庫引当・容積計算の箱明細とは分離する。
class ShipmentBoxInsert < ApplicationRecord
  include AuditLoggable

  belongs_to :shipment_box, inverse_of: :inserts
  belongs_to :order
  belongs_to :product_registry

  validates :quantity, presence: true,
                       numericality: { only_integer: true, greater_than: 0 }
end
