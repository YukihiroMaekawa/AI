# frozen_string_literal: true

# 支払い通知の発行時点スナップショットを組み立てる。
# 発行可否の判定と保存は PaymentNoticeIssuer が担い、ここでは
# 通知本体と明細へ保持する属性だけを作る。後から仕入先や発注が
# 変わっても、発行済み通知の表示と金額が変わらないようにするため。
class Billing::PaymentNoticeSnapshotBuilder
  Snapshot = Struct.new(:notice_attributes, :line_attributes, keyword_init: true)

  def self.build(supplier:, period_from:, period_to:, orders:, issued_at:)
    new(supplier: supplier, period_from: period_from, period_to: period_to,
        orders: orders, issued_at: issued_at).build
  end

  def initialize(supplier:, period_from:, period_to:, orders:, issued_at:)
    @supplier = supplier
    @period_from = period_from
    @period_to = period_to
    @orders = orders
    @issued_at = issued_at
  end

  def build
    Snapshot.new(notice_attributes: notice_attributes,
                 line_attributes: line_attributes)
  end

  private

  def notice_attributes
    amount_excluding_tax = @orders.sum(&:subtotal)
    tax_amount = @orders.sum(&:tax_total)
    {
      supplier: @supplier,
      supplier_code: @supplier.code,
      supplier_name: @supplier.name,
      closing_day: @supplier.closing_day,
      period_from: @period_from,
      period_to: @period_to,
      issued_at: @issued_at,
      amount_excluding_tax: amount_excluding_tax,
      tax_amount: tax_amount,
      amount_including_tax: amount_excluding_tax + tax_amount,
      tax_breakdown: tax_breakdown
    }
  end

  # 税率別内訳。発注ごとの内訳（端数処理済み）を TaxCalculator で
  # 税率ごとに積み上げ、JSONへ保持する形にそろえる
  def tax_breakdown
    TaxCalculator.merge_breakdowns(@orders.map(&:tax_breakdown)).map do |row|
      {
        "tax_rate" => row[:tax_rate],
        "taxable_amount" => row[:taxable_amount],
        "tax_amount" => row[:tax_amount]
      }
    end
  end

  def line_attributes
    @orders.flat_map do |order|
      order.purchase_order_lines.map { |line| attributes_for(order, line) }
    end
  end

  # 発注明細1件分の明細スナップショット
  def attributes_for(order, line)
    variant = line.product_variant
    {
      purchase_order: order,
      purchase_order_line: line,
      order_number: order.order_number,
      order_date: order.order_date,
      warehouse_label: order.warehouse.label,
      product_code: variant.product_code,
      product_name: variant.product_name,
      sales_code: variant.sales_code,
      sku: variant.sku,
      color: variant.color,
      size: variant.size,
      quantity: line.quantity,
      unit_price: line.unit_price,
      tax_rate: line.tax_rate,
      amount_excluding_tax: line.amount
    }
  end
end
