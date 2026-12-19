export type PointAdjustmentRequest = {
  id: number
  customer_id: number
  customer_code: string
  customer_name: string
  direction: string
  direction_label: string
  points: number
  reason: string | null
  status: string
  status_label: string
  status_color: string
  decision_reason: string | null
  requester_id: number
  requester_name: string
  approver_id: number
  approver_name: string
  decided_at: string | null
  created_at: string
  can_decide: boolean
}
