export type InquirySummary = {
  total_count: number
  unhandled_count: number
  in_progress_count: number
  completed_count: number
  completion_rate_percent: number
  average_response_hours: number | null
  median_response_hours: number | null
  max_response_hours: number | null
  average_message_count: number | null
  order_linked_count: number
  order_linked_rate_percent: number
  distinct_order_count: number
  orders_in_period_count: number
  orders_with_inquiry_rate_percent: number
  current_unhandled_count: number
  stale_over_alert_count: number
  stale_alert_days: number
  average_unhandled_age_days: number | null
  oldest_unhandled_age_days: number | null
}

export type CategoryRow = {
  key: string
  label: string
  count: number
  share_percent: number
  completed_count: number
  completion_rate_percent: number
  average_response_hours: number | null
  median_response_hours: number | null
  max_response_hours: number | null
  average_message_count: number | null
  order_linked_count: number
  order_linked_rate_percent: number
}

export type TrendRow = {
  key: string
  label: string
  total_count: number
  category_counts: Record<string, number>
}

export type BucketRow = {
  key: string
  label: string
  count: number
  share_percent: number
}

export type OldestRow = {
  id: number
  subject: string
  category_label: string
  received_on: string
  age_days: number
  message_count: number
  order_number: string | null
}

export type InquiryThemeAnalysis = {
  enabled: boolean
  failed: boolean
  analyzed_count: number
  themes: InquiryThemeRow[]
  trend_rows: InquiryThemeTrendRow[]
  suggestions: string[]
}

export type InquiryThemeRow = {
  name: string
  count: number
}

export type InquiryThemeTrendRow = {
  key: string
  label: string
  theme_counts: Record<string, number>
}
