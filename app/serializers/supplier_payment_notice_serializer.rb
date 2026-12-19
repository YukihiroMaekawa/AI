# frozen_string_literal: true

# 支払い通知の表示用ハッシュ組み立て。状態ラベル・締め日・請求期間・
# 税率別内訳・操作可否はサーバー側（モデル）が持ち、フロントは表示に徹する。
class SupplierPaymentNoticeSerializer
  def initialize(notice)
    @notice = notice
  end

  def base
    {
      id: @notice.id,
      number: @notice.number,
      supplier_id: @notice.supplier_id,
      supplier_code: @notice.supplier_code,
      supplier_name: @notice.supplier_name,
      supplier_label: "#{@notice.supplier_code} #{@notice.supplier_name}",
      closing_day: @notice.closing_day,
      closing_day_label: @notice.closing_day_label,
      closing_month: @notice.period_to.strftime("%Y-%m"),
      closing_month_label: @notice.closing_month_label,
      period_from: @notice.period_from.iso8601,
      period_to: @notice.period_to.iso8601,
      period_label: @notice.period_label,
      status: @notice.status,
      status_label: @notice.status_label,
      issued_at: @notice.issued_at.iso8601,
      cancelled_at: @notice.cancelled_at&.iso8601,
      lines_count: @notice.supplier_payment_notice_lines.size,
      amount_excluding_tax: @notice.amount_excluding_tax,
      tax_amount: @notice.tax_amount,
      amount_including_tax: @notice.amount_including_tax,
      cancellable: @notice.cancellable?
    }
  end

  def with_lines
    base.merge(
      lines: @notice.supplier_payment_notice_lines.map { |line| line_hash(line) },
      tax_breakdown: @notice.tax_breakdown
    )
  end

  private

  def line_hash(line)
    {
      id: line.id,
      order_number: line.order_number,
      order_date: line.order_date.iso8601,
      warehouse_label: line.warehouse_label,
      product_code: line.product_code,
      product_label: line.product_label,
      sales_code: line.sales_code,
      sku: line.sku,
      quantity: line.quantity,
      unit_price: line.unit_price,
      tax_rate: line.tax_rate,
      amount_excluding_tax: line.amount_excluding_tax
    }
  end
end
