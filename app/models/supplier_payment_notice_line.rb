# frozen_string_literal: true

# 支払い通知明細1行。発行時点の発注明細（完了した発注）1件の
# スナップショットで、発注・商品が後から変わっても通知の内容は変わらない。
# 金額は税抜（数量×単価）。税額は発注ごとに税率別で端数処理済みの
# 内訳を通知側（tax_breakdown）に保持するため、明細では持たない。
class SupplierPaymentNoticeLine < ApplicationRecord
  include AuditLoggable

  belongs_to :supplier_payment_notice
  belongs_to :purchase_order, optional: true
  belongs_to :purchase_order_line, optional: true

  validates :order_number, :warehouse_label, :product_code, :product_name,
            :sales_code, :sku, presence: true
  validates :order_date, presence: true
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
  validates :unit_price, numericality: { only_integer: true,
                                         greater_than_or_equal_to: 0 }
  validates :tax_rate, inclusion: { in: ->(_) { TaxCalculator::RATES } }
  validates :amount_excluding_tax,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :amount_consistent

  # 商品の表示名（商品名＋色・サイズ）
  def product_label
    [ product_name, color, size ].compact_blank.join(" ")
  end

  private

  # 税抜金額 = 数量 × 単価（DBのチェック制約と同じ規則）
  def amount_consistent
    return if [ quantity, unit_price, amount_excluding_tax ].any?(&:nil?)
    return if amount_excluding_tax == quantity * unit_price

    errors.add(:amount_excluding_tax, "は数量と単価の積でなければなりません")
  end
end
