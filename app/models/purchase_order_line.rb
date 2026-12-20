# frozen_string_literal: true

# 発注明細（発注ヘッダーに対するSKU×数量×税抜単価×税率の行）。
# 金額（税抜）は数量×単価。税額の計算はヘッダー側（PurchaseOrder）が
# 税率ごとにまとめて行うため、明細では持たない。
class PurchaseOrderLine < ApplicationRecord
  include AuditLoggable
  belongs_to :purchase_order
  belongs_to :product_variant

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :unit_price, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :tax_rate, presence: true, inclusion: { in: ->(_) { TaxCalculator::RATES } }
  validate :inventory_managed_variant

  # 明細金額（税抜、円）
  def amount
    quantity.to_i * unit_price.to_i
  end

  private

  def inventory_managed_variant
    return if product_variant.nil? || product_variant.inventory_managed?

    errors.add(:product_variant, "チケット商品は発注できません")
  end
end
