# frozen_string_literal: true

# 支払い通知の発行（請求管理。仕入先への支払い側）。
# 仕入先ごとの締め日で区切った請求期間の仕入れ（完了した発注。
# 入庫予定は金額を持たないため対象外）を集計し、明細と金額を
# 発行時点のスナップショットとして保持する。
#
# - 対象月は「締め日が属する月」。期間は仕入先の締め日で決まる
#   （締め日20日・対象月2026年12月なら 2026/11/21〜2026/12/20）
# - 仕入先を指定した場合はその仕入先だけ、指定しない場合は全仕入先が対象
# - 締め日がまだ来ていない・対象期間に完了した発注が無い・同じ締め日の
#   発行済み通知がある仕入先は見送る（取消済みだけなら再発行できる）
# - 税額は発注ごとに税率別で端数処理済みの合計を積み上げる
#   （明細全体で再計算すると発注側の金額とずれるため）
class Billing::PaymentNoticeIssuer
  # 発行結果。issued は今回発行した通知、skipped_count は見送った仕入先数
  Result = Struct.new(:issued, :skipped_count, keyword_init: true)

  def self.call(target_month:, supplier: nil, today: Time.zone.today)
    month = normalize_month!(target_month)
    issued = []
    skipped_count = 0
    target_suppliers(supplier).each do |target|
      notice = issue_for(month, target, today, specified: !supplier.nil?)
      next issued << notice if notice

      skipped_count += 1
    end
    Result.new(issued: issued, skipped_count: skipped_count)
  end

  # 対象月を月初日に寄せる（"2026-12" 形式と Date の両方を受ける）
  def self.normalize_month!(value)
    month = value.is_a?(Date) ? value.beginning_of_month
                              : SupplierPaymentNotice.parse_closing_month(value)
    return month if month

    raise Billing::InvalidOperation, "対象月を指定してください"
  end
  private_class_method :normalize_month!

  def self.target_suppliers(supplier)
    return [ supplier ] if supplier

    Supplier.ordered.to_a
  end
  private_class_method :target_suppliers

  # 仕入先1件分の発行。見送る場合は nil。
  # 仕入先を指定した発行で締め日がまだ来ていない場合は理由を返す
  def self.issue_for(month, supplier, today, specified:)
    period_from, period_to = supplier.closing_period(month.year, month.month)
    return not_yet_closed!(specified) if period_to > today

    orders = completed_orders(supplier, period_from, period_to)
    return nil if orders.empty?
    return nil if issued_exists?(supplier, period_to)

    create_notice(supplier, period_from, period_to, orders)
  rescue ActiveRecord::RecordNotUnique
    # 同時発行で部分ユニークインデックスに当たった場合は発行済みとして見送る
    nil
  end
  private_class_method :issue_for

  def self.not_yet_closed!(specified)
    return nil unless specified

    raise Billing::InvalidOperation, "締め日がまだ来ていないため発行できません"
  end
  private_class_method :not_yet_closed!

  def self.completed_orders(supplier, period_from, period_to)
    PurchaseOrder.where(supplier: supplier, status: :completed,
                        order_date: period_from..period_to)
                 .includes(:warehouse,
                           purchase_order_lines: { product_variant: :product })
                 .order(:order_date, :order_number).to_a
  end
  private_class_method :completed_orders

  def self.issued_exists?(supplier, period_to)
    SupplierPaymentNotice.exists?(supplier: supplier, period_to: period_to,
                                  status: :issued)
  end
  private_class_method :issued_exists?

  def self.create_notice(supplier, period_from, period_to, orders)
    amount_excluding_tax = orders.sum(&:subtotal)
    tax_amount = orders.sum(&:tax_total)
    SupplierPaymentNotice.transaction do
      notice = SupplierPaymentNotice.create!(
        supplier: supplier,
        supplier_code: supplier.code,
        supplier_name: supplier.name,
        closing_day: supplier.closing_day,
        period_from: period_from,
        period_to: period_to,
        issued_at: Time.current,
        amount_excluding_tax: amount_excluding_tax,
        tax_amount: tax_amount,
        amount_including_tax: amount_excluding_tax + tax_amount,
        tax_breakdown: tax_breakdown(orders)
      )
      orders.each do |order|
        order.purchase_order_lines.each do |line|
          notice.supplier_payment_notice_lines.create!(line_attributes(order, line))
        end
      end
      notice
    end
  end
  private_class_method :create_notice

  # 税率別内訳。発注ごとの内訳（端数処理済み）を税率ごとに積み上げる
  def self.tax_breakdown(orders)
    grouped = orders.flat_map(&:tax_breakdown).group_by { |row| row[:tax_rate] }
    grouped.sort_by { |rate, _rows| -rate }.map do |rate, rows|
      {
        "tax_rate" => rate,
        "taxable_amount" => rows.sum { |row| row[:taxable_amount] },
        "tax_amount" => rows.sum { |row| row[:tax_amount] }
      }
    end
  end
  private_class_method :tax_breakdown

  # 発注明細1件分の明細スナップショット
  def self.line_attributes(order, line)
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
  private_class_method :line_attributes
end
