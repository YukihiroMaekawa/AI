export type Candidate = {
  id: number
  code: string
  name: string
  email: string
  point_balance: number
  rank: number
  rank_label: string
  orders_count: number
  last_ordered_at: string | null
  mailable: boolean
}

export type SegmentConditions = {
  min_point_balance: string
  has_expiring_points: string
  min_orders_count: string
  min_rank: string
  last_order_before_days: string
  include_never_ordered: string
}

export type CampaignSummary = {
  id: number
  subject: string
  recipients_count: number
  sent_count: number
  batch_run_id: number | null
  created_at: string
}
