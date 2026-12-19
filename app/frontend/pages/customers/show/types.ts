import type { InquiryMessageEntry } from '../../../components/InquiryChat'
import type { Customer } from '../indexView'
import type { Inquiry } from '../../inquiries/indexView'
import type { StatusInfo } from '../../../types'

export type PointTransaction = {
  id: number
  kind: string
  kind_label: string
  points: number
  // 符号付きポイント（増える種別は正、減る種別は負。サーバー側で判定済み）
  signed_points: number
  balance_after: number
  // 手動調整・失効は注文に紐付かないため null、手動調整は理由を持つ
  order_number: string | null
  reason: string | null
  created_at: string
}

// ポイントの付与単位（有効期限ロット）。期限が近いかはサーバー判定
export type PointLot = {
  id: number
  source_label: string
  granted_points: number
  remaining_points: number
  expires_on: string
  expiring_soon: boolean
}

// ポイント手動増減フォームの入力値
export type PointAdjustmentForm = {
  direction: 'increase' | 'decrease'
  points: string
  reason: string
}

export type PendingPointAdjustmentRequest = {
  id: number
  direction_label: string
  points: number
  requester_name: string
  approver_name: string
  created_at: string
}

export type CustomerOrder = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  delivery_date: string
  // 合計金額（税込）。価格未設定の明細を含む注文では null
  total_amount: number | null
  used_points: number
  earned_points: number
} & StatusInfo

export type CustomerInquiry = Inquiry & { messages: InquiryMessageEntry[] }

export type CustomerDetail = Customer & {
  point_lots: PointLot[]
  point_lots_total_count: number
  expiring_soon_points: number
  expiring_soon_days: number
  nearest_point_expires_on: string | null
  point_transactions: PointTransaction[]
  orders: CustomerOrder[]
  orders_total_count: number
  inquiries: CustomerInquiry[]
  inquiries_total_count: number
  pending_point_adjustment_requests: PendingPointAdjustmentRequest[]
}
