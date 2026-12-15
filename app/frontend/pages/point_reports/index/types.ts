export type PointSummary = {
  liability_points: number
  customers_with_balance: number
  total_customers: number
  lot_remaining_points: number
  discrepancy_points: number
  expiring_soon_points: number
  expiring_soon_days: number
  overdue_points: number
  has_discrepancy: boolean
  revocation_debt_points: number
}

export type MovementRow = {
  key: string
  label: string
  earned_points: number
  redeemed_points: number
  refunded_points: number
  expired_points: number
  revoked_points: number
  revocation_restored_points: number
  manual_increase_points: number
  manual_decrease_points: number
  manual_net_points: number
  net_change_points: number
  expiry_rate_percent: number | null
}

export type ExpiryRow = {
  key: string
  label: string
  points: number
  customer_count: number
  lot_count: number
  share_percent: number
}

export type RankRow = {
  rank: number
  label: string
  point_rate_percent: number
  min_cumulative_amount: number
  customer_count: number
  customer_share_percent: number
  point_balance: number
  share_percent: number
}
