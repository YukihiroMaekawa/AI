import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Paper, Table, Text } from '@mantine/core'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import { formatDateTime } from '../../lib/format'
import type { StatusInfo } from '../../types'

export type BatchRun = {
  id: number
  kind: string
  kind_label: string
  running: boolean
  total_count: number | null
  total_count_label: string
  success_count: number
  failure_count: number
  error_message: string | null
  created_at: string | null
  started_at: string | null
  finished_at: string | null
  duration_seconds: number | null
  details?: {
    label: string
    ok: boolean
    reason: string | null
    row_id?: number
    retryable?: boolean
  }[]
} & StatusInfo

// プレゼンテーションコンポーネント: props だけで描画する
export default function BatchesIndexView({ batches }: { batches: BatchRun[] }) {
  return (
    <div>
      <PageTitle mb="lg">バッチ管理</PageTitle>
      {batches.length === 0 ? (
        <Text c="dimmed">バッチ処理の履歴はまだありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ID</Table.Th>
                <Table.Th>種別</Table.Th>
                <Table.Th>ステータス</Table.Th>
                <Table.Th>件数（対象 / 成功 / 失敗）</Table.Th>
                <Table.Th>開始</Table.Th>
                <Table.Th>終了</Table.Th>
                <Table.Th>処理時間</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {batches.map((batch) => (
                <Table.Tr key={batch.id}>
                  <Table.Td>
                    <Link href={`/batch_runs/${batch.id}`}>#{batch.id}</Link>
                  </Table.Td>
                  <Table.Td>{batch.kind_label}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={batch.status} label={batch.status_label} />
                  </Table.Td>
                  <Table.Td>
                    {batch.total_count_label} / {batch.success_count} / {batch.failure_count}
                  </Table.Td>
                  <Table.Td>{formatDateTime(batch.started_at)}</Table.Td>
                  <Table.Td>{formatDateTime(batch.finished_at)}</Table.Td>
                  <Table.Td>
                    {batch.duration_seconds != null ? `${batch.duration_seconds}秒` : '-'}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </div>
  )
}
