import { Alert, Card, SimpleGrid, Text } from '@mantine/core'
import { TriangleAlert } from 'lucide-react'
import { formatNumber } from '../../../lib/format'
import { points, signedPoints } from './format'
import type { PointSummary } from './types'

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

// 現在の未使用残高などのサマリー（差異があれば注意表示つき）
export default function SummaryView({ summary }: { summary: PointSummary }) {
  return (
    <>
      {summary.has_discrepancy && (
        <Alert
          color="yellow"
          icon={<TriangleAlert size={16} />}
          title="ポイント残高とロット残りに差があります"
          mb="lg"
        >
          顧客残高の合計と有効期限ロットの残り合計に
          {signedPoints(summary.discrepancy_points)}
          の差があります。ポイント操作で整合が取られるまでは、負債額を残高合計で見てください
        </Alert>
      )}

      <SimpleGrid cols={{ base: 1, sm: 2, lg: 4 }} mb="lg">
        <SummaryCard
          label="未使用残高合計"
          value={points(summary.liability_points)}
          note={`1pt＝1円で ${formatNumber(summary.liability_points)}円分`}
        />
        <SummaryCard
          label="残高のある顧客"
          value={`${formatNumber(summary.customers_with_balance)}人`}
          note={`全${formatNumber(summary.total_customers)}人中`}
        />
        <SummaryCard
          label={`${summary.expiring_soon_days}日以内に期限が来るポイント`}
          value={points(summary.expiring_soon_points)}
          note="期限間近の未使用残高"
        />
        <SummaryCard
          label="期限を過ぎて失効待ちのポイント"
          value={points(summary.overdue_points)}
          note="次回失効処理で残高から引かれます"
        />
        <SummaryCard
          label="付与取消の未回収分"
          value={points(summary.revocation_debt_points)}
          note="次回以降の付与・返還・手動追加から差し引かれます"
        />
      </SimpleGrid>
    </>
  )
}
