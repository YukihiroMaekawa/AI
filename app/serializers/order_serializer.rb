# frozen_string_literal: true

# 注文の基本情報を各画面共通の形に整える。
# 画面ごとに必要な項目が違うため、base（共通部品）を各コントローラが
# slice / merge して使う。
class OrderSerializer
  def initialize(order)
    @order = order
  end

  def base
    {
      id: @order.id,
      order_number: @order.order_number,
      product_label: product_summary_label,
      quantity: @order.total_quantity,
      recipient_name: @order.recipient_name,
      recipient_address: @order.recipient_address,
      recipient_phone: @order.recipient_phone || "",
      delivery_date: @order.delivery_date&.iso8601,
      carrier: @order.carrier,
      carrier_label: @order.carrier_label,
      status: @order.status,
      status_label: @order.status_label,
      warehouse_id: @order.warehouse_id,
      warehouse_label: @order.warehouse&.label
    }
  end

  # 注文明細（商品ラベルと個数）
  def lines
    @order.order_lines.map { |line|
      { product_label: line.product.label, quantity: line.quantity }
    }
  end

  # base に明細を加えた形（注文一覧・引当画面で使う）
  def with_lines
    base.merge(lines: lines)
  end

  private

  # 一覧表示用の商品サマリー（先頭明細のラベル＋他N件）
  def product_summary_label
    lines = @order.order_lines
    return "" if lines.empty?

    "#{lines.first.product.label}#{lines.size > 1 ? " 他#{lines.size - 1}件" : ''}"
  end
end
