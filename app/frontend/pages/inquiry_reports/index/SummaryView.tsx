import { Card, SimpleGrid, Text } from '@mantine/core'
import { formatNumber } from '../../../lib/format'
import { averageCount, days, hours, percent } from './format'
import type { InquirySummary } from './types'

function SummaryCard({ label, value, note }: { label: string; value: string; note: string }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Text c="dimmed" size="sm">
        {label}
      </Text>
      <Text fw={700} size="xl">
        {value}
      </Text>
      <Text c="dimmed" size="sm">
        {note}
      </Text>
    </Card>
  )
}

// 期間内の全体像と、現在の未対応の滞留
export default function SummaryView({ summary }: { summary: InquirySummary }) {
  return (
    <SimpleGrid cols={{ base: 1, sm: 2, lg: 4 }} mb="lg">
      <SummaryCard
        label="受付件数"
        value={`${formatNumber(summary.total_count)}件`}
        note={`未対応 ${formatNumber(summary.unhandled_count)}件 / 対応中 ${formatNumber(summary.in_progress_count)}件 / 完了 ${formatNumber(summary.completed_count)}件`}
      />
      <SummaryCard
        label="完了率"
        value={percent(summary.completion_rate_percent)}
        note={`完了 ${formatNumber(summary.completed_count)}件`}
      />
      <SummaryCard
        label="平均対応時間"
        value={hours(summary.average_response_hours)}
        note={`中央値 ${hours(summary.median_response_hours)} / 最長 ${hours(summary.max_response_hours)}`}
      />
      <SummaryCard
        label="平均発言数"
        value={averageCount(summary.average_message_count)}
        note="1件あたりのやり取りの往復"
      />
      <SummaryCard
        label="注文に紐付いた問い合わせ"
        value={`${formatNumber(summary.order_linked_count)}件`}
        note={`受付の ${percent(summary.order_linked_rate_percent)} / 対象注文 ${formatNumber(summary.distinct_order_count)}件`}
      />
      <SummaryCard
        label="問い合わせの付いた注文の割合"
        value={percent(summary.orders_with_inquiry_rate_percent)}
        note={`期間内の注文 ${formatNumber(summary.orders_in_period_count)}件中 ${formatNumber(summary.distinct_order_count)}件`}
      />
      <SummaryCard
        label="現在の未対応"
        value={`${formatNumber(summary.current_unhandled_count)}件`}
        note={`平均滞留 ${days(summary.average_unhandled_age_days)} / 最長 ${days(summary.oldest_unhandled_age_days)}`}
      />
      <SummaryCard
        label={`${summary.stale_alert_days}日を超えた未対応`}
        value={`${formatNumber(summary.stale_over_alert_count)}件`}
        note="期間によらない現在の滞留"
      />
    </SimpleGrid>
  )
}
