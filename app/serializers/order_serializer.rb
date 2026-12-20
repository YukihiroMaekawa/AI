# frozen_string_literal: true

# 注文の基本情報を各画面共通の形に整える。
# 画面ごとに必要な項目が違うため、base（共通部品）を各コントローラが
# slice / merge して使う。
class OrderSerializer
  include LineSummary

  def initialize(order)
    @order = order
  end

  def base
    overdue = @order.overdue?
    {
      id: @order.id,
      order_number: @order.order_number,
      product_label: product_summary_label,
      quantity: @order.total_quantity,
      customer_id: @order.customer_id,
      customer_code: @order.customer&.code,
      customer_name: @order.customer&.name,
      customer_label: @order.customer&.label,
      used_points: @order.used_points,
      earned_points: @order.earned_points,
      recipient_name: @order.recipient_name,
      recipient_address: @order.recipient_address,
      recipient_phone: @order.recipient_phone || "",
      recipient_latitude: @order.recipient_latitude,
      recipient_longitude: @order.recipient_longitude,
      delivery_date: @order.delivery_date&.iso8601,
      arrival_window_start_at: @order.arrival_window_start_at&.in_time_zone&.iso8601,
      arrival_window_end_at: @order.arrival_window_end_at&.in_time_zone&.iso8601,
      arrival_window_label: @order.arrival_window_label,
      delivery_time_slot: @order.delivery_time_slot,
      delivery_time_slot_label: @order.delivery_time_slot_label,
      carrier: @order.carrier,
      carrier_label: @order.carrier_label,
      payment_method: @order.payment_method,
      payment_method_label: @order.payment_method_label,
      # カード決済の状態（カード以外は「対象外」）とカード登録の要否。
      # 判定はサーバー側（OrderCardPayment）が正。入金データは入金済みのみ
      payment_status: @order.payment_status,
      payment_status_label: @order.card_payment_status_label,
      card_registration_required: @order.card_registration_required?,
      # 入金データは決済済みの注文にだけ存在するため、未決済では引かない
      # （引当・箱割り一覧など未決済注文のリストで N+1 にしない）
      order_payment: payment_receipt,
      status: @order.status,
      status_label: @order.status_label,
      # 操作可否はサーバー側（モデル）の判定結果を渡す（フロントは表示に徹する）
      awaiting_allocation: @order.awaiting_allocation?,
      packable: @order.packable?,
      boxed: @order.boxed?,
      editable: @order.editable?,
      deletable: @order.deletable?,
      ticket_issuable: @order.ticket_issuable?,
      # 遅延の判定と日数はサーバー側（モデル）で算出して渡す（フロントは表示に徹する）
      overdue: overdue,
      days_overdue: overdue ? @order.days_overdue : nil,
      warehouse_id: @order.warehouse_id,
      warehouse_label: @order.warehouse&.label,
      # 金額は明細の単価スナップショットからサーバー側で計算する。
      # 価格未設定の明細を含む注文では nil（画面では「未設定」表示）
      subtotal: @order.subtotal,
      tax_breakdown: @order.tax_breakdown,
      tax_total: @order.tax_total,
      discount_total: @order.discount_total,
      point_discount_amount: @order.point_discount_amount,
      total_amount: @order.total_amount
    }
  end

  # 明細（商品ラベルと個数に、単価スナップショットと明細金額を加えた形）
  def lines
    line_records.map do |line|
      { product_label: line.product_variant.label, quantity: line.quantity,
        unit_price: line.unit_price, tax_rate: line.tax_rate, amount: line.amount,
        coupon_code: line.coupon_code,
        coupon_discount_amount: line.coupon_discount_amount }
    end
  end

  private

  def payment_receipt
    return nil unless @order.payment_paid?

    receipt = @order.order_payment
    return nil unless receipt

    {
      payment_method_label: receipt.payment_method_label,
      amount: receipt.amount,
      received_at: receipt.received_at.in_time_zone.strftime("%Y-%m-%d %H:%M")
    }
  end

  def line_records
    @order.order_lines
  end
end
