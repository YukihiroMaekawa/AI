import { Badge, Button, Card, Group, Select, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { Play } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import { formatDateTime } from '../../lib/format'
import type { StatusInfo, ScreenPermissions } from '../../types'

export type SimulationRun = {
  id: number
  trigger_label: string
  executed_at: string
  orders_count: number
  allocatable_count: number
  inbound_covered_count: number
  shortage_count: number
}

export type SimulationHistoryEntry = SimulationRun

export type SimulationResult = {
  id: number
  order_number: string
  delivery_date: string
  available_date: string | null
  in_time: boolean | null
  shortages: {
    product_code: string
    product_name: string
    required_quantity: number
    shortage_quantity: number
  }[]
} & StatusInfo

function InTimeBadge({ inTime }: { inTime: boolean | null }) {
  // in_time は入庫予定で賄える判定のときだけサーバーが設定する
  if (inTime === null) return null
  if (inTime) {
    return (
      <Badge color="teal" variant="light" ml="sm">
        配送予定日に間に合う
      </Badge>
    )
  }
  return (
    <Badge color="red" variant="light" ml="sm">
      配送予定日に間に合わない
    </Badge>
  )
}

function shortagesLabel(result: SimulationResult) {
  if (result.shortages.length === 0) return '-'
  return result.shortages
    .map(
      (shortage) =>
        `${shortage.product_code} ${shortage.product_name}（必要${shortage.required_quantity}・不足${shortage.shortage_quantity}）`,
    )
    .join('、')
}

function ResultsTable({ results }: { results: SimulationResult[] }) {
  if (results.length === 0) {
    return (
      <Text c="dimmed" size="sm">
        対象の未引当注文はありませんでした
      </Text>
    )
  }
  return (
    <ScrollableTable highlightOnHover>
      <Table.Thead>
        <Table.Tr>
          <Table.Th>注文番号</Table.Th>
          <Table.Th>配送予定日</Table.Th>
          <Table.Th>判定</Table.Th>
          <Table.Th>賄える入庫予定日</Table.Th>
          <Table.Th>不足明細</Table.Th>
        </Table.Tr>
      </Table.Thead>
      <Table.Tbody>
        {results.map((result) => (
          <Table.Tr key={result.id}>
            <Table.Td>{result.order_number}</Table.Td>
            <Table.Td>{result.delivery_date}</Table.Td>
            <Table.Td>
              <StatusBadge status={result.status} label={result.status_label} />
              <InTimeBadge inTime={result.in_time} />
            </Table.Td>
            <Table.Td>{result.available_date ?? '-'}</Table.Td>
            <Table.Td>{shortagesLabel(result)}</Table.Td>
          </Table.Tr>
        ))}
      </Table.Tbody>
    </ScrollableTable>
  )
}

function RunResults({
  run,
  results,
  resultsTotal,
  resultsHiddenCount,
}: {
  run: SimulationRun | null
  results: SimulationResult[]
  resultsTotal: number
  resultsHiddenCount: number
}) {
  if (run === null) {
    return (
      <Card withBorder radius="lg" padding="lg">
        <Text c="dimmed" size="sm">
          まだ実行結果がありません。「今すぐ実行」からシミュレーションを実行してください
        </Text>
      </Card>
    )
  }
  return (
    <>
      <Text size="sm" mb="md">
        {formatDateTime(run.executed_at)} 実行（{run.trigger_label}）／ 対象 {run.orders_count}
        件：引当可能 {run.allocatable_count}件・入庫予定で賄える {run.inbound_covered_count}
        件・欠品 {run.shortage_count}件
      </Text>
      <Card withBorder radius="lg" padding="lg">
        <ResultsTable results={results} />
        {resultsHiddenCount > 0 && (
          <Text c="dimmed" size="sm" mt="sm">
            配送予定日の早い順に {results.length} 件を表示しています（全 {resultsTotal} 件中、他{' '}
            {resultsHiddenCount} 件）
          </Text>
        )}
      </Card>
    </>
  )
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
// （判定はサーバー側の Orders::ShortageSimulator が決める）
export default function ShortageSimulationsIndexView({
  permissions,
  run,
  results,
  resultsTotal,
  resultsHiddenCount,
  history,
  running,
  onExecute,
  onSelectRun,
}: {
  permissions: ScreenPermissions
  run: SimulationRun | null
  results: SimulationResult[]
  resultsTotal: number
  resultsHiddenCount: number
  history: SimulationHistoryEntry[]
  running: boolean
  onExecute: () => void
  onSelectRun: (runId: string | null) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>欠品シミュレーション</PageTitle>
        {permissions.create && (
          <Button leftSection={<Play size={16} />} onClick={onExecute} disabled={running}>
            {running ? '実行中…' : '今すぐ実行'}
          </Button>
        )}
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        未引当の注文が、在庫と入庫予定で配送予定日までに賄えるかを判定します。毎日午前4時に自動実行されます
      </Text>

      {history.length > 0 && (
        <Select
          label="実行履歴"
          mb="md"
          w={420}
          value={run ? String(run.id) : null}
          onChange={onSelectRun}
          data={history.map((entry) => ({
            value: String(entry.id),
            label: `${formatDateTime(entry.executed_at)}（${entry.trigger_label}）欠品 ${entry.shortage_count}件`,
          }))}
        />
      )}

      <RunResults
        run={run}
        results={results}
        resultsTotal={resultsTotal}
        resultsHiddenCount={resultsHiddenCount}
      />
    </div>
  )
}
