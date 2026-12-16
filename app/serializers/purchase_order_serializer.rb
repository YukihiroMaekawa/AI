# frozen_string_literal: true

# 発注の基本情報を各画面共通の形に整える。
# 金額・税額と操作可否の判定はサーバー側（モデル）の結果を渡す。
class PurchaseOrderSerializer
  include LineSummary

  def initialize(purchase_order)
    @purchase_order = purchase_order
  end

  def base
    {
      id: @purchase_order.id,
      order_number: @purchase_order.order_number,
      product_label: product_summary_label,
      quantity: @purchase_order.total_quantity,
      supplier_id: @purchase_order.supplier_id,
      supplier_label: @purchase_order.supplier.label,
      supplier_name: @purchase_order.supplier.name,
      warehouse_id: @purchase_order.warehouse_id,
      warehouse_label: @purchase_order.warehouse.label,
      order_date: @purchase_order.order_date&.iso8601,
      desired_delivery_date: @purchase_order.desired_delivery_date&.iso8601,
      status: @purchase_order.status,
      status_label: @purchase_order.status_label,
      subtotal: @purchase_order.subtotal,
      tax_total: @purchase_order.tax_total,
      total_amount: @purchase_order.total_amount,
      tax_breakdown: @purchase_order.tax_breakdown,
      # 操作可否はサーバー側の判定結果を渡す（フロントは表示に徹する）
      editable: @purchase_order.editable?,
      deletable: @purchase_order.deletable?,
      placeable: @purchase_order.placeable?,
      completable: @purchase_order.completable?,
      cancellable: @purchase_order.cancellable?
    }
  end

  # 明細（単価・税率・金額まで含む詳細表示と編集フォームの初期値用）
  def detail_lines
    @purchase_order.purchase_order_lines.map { |line|
      { id: line.id,
        product_variant_id: line.product_variant_id,
        product_label: line.product_variant.sku_label,
        quantity: line.quantity,
        unit_price: line.unit_price,
        tax_rate: line.tax_rate,
        amount: line.amount }
    }
  end

  def with_detail_lines
    base.merge(lines: detail_lines)
  end

  private

  def line_label(line)
    line.product_variant.sku_label
  end

  def line_records
    @purchase_order.purchase_order_lines
  end
end
