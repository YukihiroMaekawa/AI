export type OrderLineForm = { product_variant_id: number | string; quantity: number }

// 金額表示用（サーバー側で計算済み。編集画面でのみ渡される）
export type OrderAmounts = {
  lines: {
    product_label: string
    quantity: number
    unit_price: number | null
    tax_rate: number | null
    amount: number | null
    coupon_code: string | null
    coupon_discount_amount: number
  }[]
  subtotal: number | null
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  tax_total: number | null
  discount_total: number | null
  point_discount_amount: number | null
  total_amount: number | null
}

// ポイント表示（残高・期限・利用可能上限・付与見込み。計算はサーバー側）
export type OrderPointPreview = {
  customer_id: number
  point_balance: number
  current_used_points: number
  available_points: number
  expiring_soon_points: number
  expiring_soon_days: number
  nearest_point_expires_on: string | null
  rank_label: string
  point_rate_percent: number
  total_before_points: number | null
  usable_limit: number | null
  earned_points_estimate: number | null
}

export type OrderFormData = {
  order_number: string
  customer_id: number | string
  used_points: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  recipient_latitude: string | number
  recipient_longitude: string | number
  delivery_date: string
  delivery_time_slot: string
  status_label: string
  carrier: string
  payment_method: string
  lines: OrderLineForm[]
}
