# frozen_string_literal: true

# 注文明細（注文ヘッダーに対する商品×個数の行）。
class OrderLine < ApplicationRecord
  include AuditLoggable
  belongs_to :order
  belongs_to :product
  has_many :allocations, dependent: :destroy

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :product_id, uniqueness: { scope: :order_id }
end
