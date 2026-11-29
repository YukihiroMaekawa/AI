import { Link } from '@inertiajs/react'
import { Badge, Paper, Table, Text, Title } from '@mantine/core'

export type BatchRun = {
  id: number
  kind: string
  kind_label: string
  status: string
  status_label: string
  running: boolean
  total_count: number
  success_count: number
  failure_count: number
  error_message: string | null
  created_at: string | null
  started_at: string | null
  finished_at: string | null
  duration_seconds: number | null
  details?: { label: string; ok: boolean; reason: string | null }[]
}

const STATUS_COLORS: Record<string, string> = {
  queued: 'gray',
  processing: 'blue',
  completed: 'teal',
  failed: 'red',
}

export function BatchStatusBadge({ batch }: { batch: BatchRun }) {
  return (
    <Badge color={STATUS_COLORS[batch.status] || 'gray'} variant="light">
      {batch.status_label}
    </Badge>
  )
}

export function formatTime(value: string | null) {
  if (!value) return '-'
  const d = new Date(value)
  return d.toLocaleString('ja-JP', { hour12: false })
}

// プレゼンテーションコンポーネント: props だけで描画する
export default function BatchesIndexView({ batches }: { batches: BatchRun[] }) {
  return (
    <div>
      <Title order={2} mb="lg">
        バッチ管理
      </Title>
      {batches.length === 0 ? (
        <Text c="dimmed">バッチ処理の履歴はまだありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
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
                    <BatchStatusBadge batch={batch} />
                  </Table.Td>
                  <Table.Td>
                    {batch.total_count} / {batch.success_count} / {batch.failure_count}
                  </Table.Td>
                  <Table.Td>{formatTime(batch.started_at)}</Table.Td>
                  <Table.Td>{formatTime(batch.finished_at)}</Table.Td>
                  <Table.Td>
                    {batch.duration_seconds != null ? `${batch.duration_seconds}秒` : '-'}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}
    </div>
  )
}
