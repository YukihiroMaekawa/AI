import {
  Alert,
  Button,
  Card,
  Group,
  SegmentedControl,
  SimpleGrid,
  Stack,
  Table,
  Text,
  TextInput,
  Title,
} from '@mantine/core'
import { Download, TriangleAlert } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import { formatNumber } from '../../lib/format'
import type { Pagination, ValueOption } from '../../types'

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

function points(value: number) {
  return `${formatNumber(value)}pt`
}

function signedPoints(value: number) {
  return value > 0 ? `+${points(value)}` : points(value)
}

function percent(value: number | null) {
  return value === null ? '—' : `${value.toFixed(2)}%`
}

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

function MovementCells({ row }: { row: MovementRow }) {
  return (
    <>
      <Table.Td>{points(row.earned_points)}</Table.Td>
      <Table.Td>{points(row.redeemed_points)}</Table.Td>
      <Table.Td>{points(row.refunded_points)}</Table.Td>
      <Table.Td>{points(row.expired_points)}</Table.Td>
      <Table.Td>{points(row.revoked_points)}</Table.Td>
      <Table.Td>{points(row.revocation_restored_points)}</Table.Td>
      <Table.Td>{points(row.manual_increase_points)}</Table.Td>
      <Table.Td>{points(row.manual_decrease_points)}</Table.Td>
      <Table.Td>{signedPoints(row.manual_net_points)}</Table.Td>
      <Table.Td>{signedPoints(row.net_change_points)}</Table.Td>
      <Table.Td>{percent(row.expiry_rate_percent)}</Table.Td>
    </>
  )
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
export default function PointReportsIndexView({
  formFrom,
  formTo,
  granularity,
  granularityOptions,
  summary,
  movementRows,
  pagination,
  movementTotal,
  expiryRows,
  rankRows,
  exportHref,
  onFormFromChange,
  onFormToChange,
  onApplyPeriod,
  onChangeGranularity,
  onPageChange,
}: {
  formFrom: string
  formTo: string
  granularity: string
  granularityOptions: ValueOption[]
  summary: PointSummary
  movementRows: MovementRow[]
  pagination: Pagination
  movementTotal: MovementRow
  expiryRows: ExpiryRow[]
  rankRows: RankRow[]
  exportHref: string
  onFormFromChange: (value: string) => void
  onFormToChange: (value: string) => void
  onApplyPeriod: () => void
  onChangeGranularity: (value: string) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>ポイントレポート</PageTitle>
        <Button
          component="a"
          href={exportHref}
          variant="default"
          leftSection={<Download size={16} />}
        >
          CSVダウンロード
        </Button>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        現在の未使用残高（将来の割引原資）と、指定期間の付与・利用・失効などの動きを集計します
      </Text>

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

      <Group mb="md" align="flex-end">
        <TextInput
          label="集計期間（から）"
          type="date"
          value={formFrom}
          onChange={(e) => onFormFromChange(e.target.value)}
        />
        <TextInput
          label="集計期間（まで）"
          type="date"
          value={formTo}
          onChange={(e) => onFormToChange(e.target.value)}
        />
        <Button variant="default" onClick={onApplyPeriod}>
          表示
        </Button>
        <div>
          <Text size="sm" mb={4}>
            粒度
          </Text>
          <SegmentedControl
            value={granularity}
            onChange={onChangeGranularity}
            data={granularityOptions}
          />
        </div>
      </Group>

      <Stack gap="lg">
        <Card withBorder radius="lg" padding="lg">
          <Title order={3} mb="xs">
            期間中の増減
          </Title>
          <Text c="dimmed" size="sm" mb="md">
            失効率は、失効ポイントを付与・返還・手動追加・付与取消の復元の合計で割った割合です
          </Text>
          {movementRows.length === 0 ? (
            <Text c="dimmed" size="sm">
              指定した期間のポイント履歴がありません
            </Text>
          ) : (
            <ScrollableTable highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>期間</Table.Th>
                  <Table.Th>付与</Table.Th>
                  <Table.Th>利用</Table.Th>
                  <Table.Th>返還</Table.Th>
                  <Table.Th>失効</Table.Th>
                  <Table.Th>付与取消</Table.Th>
                  <Table.Th>付与取消の復元</Table.Th>
                  <Table.Th>手動追加</Table.Th>
                  <Table.Th>手動削減</Table.Th>
                  <Table.Th>手動増減（純額）</Table.Th>
                  <Table.Th>増減（純額）</Table.Th>
                  <Table.Th>失効率</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {movementRows.map((row) => (
                  <Table.Tr key={row.key}>
                    <Table.Td>{row.label}</Table.Td>
                    <MovementCells row={row} />
                  </Table.Tr>
                ))}
                <Table.Tr style={{ fontWeight: 700 }}>
                  <Table.Td>{movementTotal.label}</Table.Td>
                  <MovementCells row={movementTotal} />
                </Table.Tr>
              </Table.Tbody>
            </ScrollableTable>
          )}
          <Pager pagination={pagination} onPageChange={onPageChange} />
        </Card>

        <Card withBorder radius="lg" padding="lg">
          <Title order={3} mb="md">
            有効期限別残高
          </Title>
          {expiryRows.length === 0 ? (
            <Text c="dimmed" size="sm">
              未使用のポイントロットがありません
            </Text>
          ) : (
            <ScrollableTable highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>有効期限</Table.Th>
                  <Table.Th>残高</Table.Th>
                  <Table.Th>割合</Table.Th>
                  <Table.Th>顧客数</Table.Th>
                  <Table.Th>ロット数</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {expiryRows.map((row) => (
                  <Table.Tr key={row.key}>
                    <Table.Td>{row.label}</Table.Td>
                    <Table.Td>{points(row.points)}</Table.Td>
                    <Table.Td>{percent(row.share_percent)}</Table.Td>
                    <Table.Td>{formatNumber(row.customer_count)}人</Table.Td>
                    <Table.Td>{formatNumber(row.lot_count)}件</Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </ScrollableTable>
          )}
        </Card>

        <Card withBorder radius="lg" padding="lg">
          <Title order={3} mb="md">
            顧客ランク分布
          </Title>
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ランク</Table.Th>
                <Table.Th>還元率</Table.Th>
                <Table.Th>累計購入金額の下限</Table.Th>
                <Table.Th>顧客数</Table.Th>
                <Table.Th>顧客割合</Table.Th>
                <Table.Th>ポイント残高</Table.Th>
                <Table.Th>残高割合</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rankRows.map((row) => (
                <Table.Tr key={row.rank}>
                  <Table.Td>{row.label}</Table.Td>
                  <Table.Td>{row.point_rate_percent}%</Table.Td>
                  <Table.Td>{formatNumber(row.min_cumulative_amount)}円</Table.Td>
                  <Table.Td>{formatNumber(row.customer_count)}人</Table.Td>
                  <Table.Td>{percent(row.customer_share_percent)}</Table.Td>
                  <Table.Td>{points(row.point_balance)}</Table.Td>
                  <Table.Td>{percent(row.share_percent)}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Card>
      </Stack>
    </div>
  )
}
