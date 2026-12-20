export type AiAgentRequest = {
  id: number
  action_type: string
  action_type_label: string
  status: string
  status_label: string
  status_color: string
  failed: boolean
  title: string
  body: string
  review_note: string | null
  requester_name: string
  source_label: string
  source_path: string | null
  payload: Record<string, unknown>
  result_payload: Record<string, unknown>
  result_record_path: string | null
  result_record_label: string | null
  can_mark_truck_purchase_order_registered: boolean
  reply_draft: string | null
  result_message: string | null
  decision_reason: string | null
  decided_by_name: string | null
  detected_on: string
  created_at: string
  decided_at: string | null
  executed_at: string | null
  can_decide: boolean
}
