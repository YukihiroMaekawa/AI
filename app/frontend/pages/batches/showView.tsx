import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Alert, Button, Group, Paper, Stack, Table, Text } from '@mantine/core'
import { AlertCircle, ArrowLeft, RefreshCw, RotateCcw } from 'lucide-react'
import { BatchRun } from './indexView'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import { formatDateTime } from '../../lib/format'

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function BatchShowView({
  batch,
  onRefresh,
  canRetry,
  onRetry,
}: {
  batch: BatchRun
  onRefresh: () => void
  canRetry: boolean
  onRetry: (rowId: number) => void
}) {
  const details = batch.details ?? []
  const hasPaymentImportRows = details.some((detail) => detail.row_id != null)
  return (
    <div>
      <PageTitle mb="lg">バッチ詳細 #{batch.id}</PageTitle>

      <Paper withBorder radius="md" p="md" mb="lg">
        <Stack gap={4}>
          <Text>
            種別:{' '}
            <Text span fw={600}>
              {batch.kind_label}
            </Text>
          </Text>
          <Group gap="xs">
            <Text>ステータス:</Text>
            <StatusBadge status={batch.status} label={batch.status_label} />
            {batch.running && (
              <Text size="sm" c="dimmed">
                処理中です。この画面は自動で更新されます
              </Text>
            )}
          </Group>
          <Text>
            件数: 対象 {batch.total_count_label} / 成功 {batch.success_count} / 失敗{' '}
            {batch.failure_count}
          </Text>
          <Text>受付: {formatDateTime(batch.created_at)}</Text>
          <Text>開始: {formatDateTime(batch.started_at)}</Text>
          <Text>
            終了: {formatDateTime(batch.finished_at)}
            {batch.duration_seconds != null && `（${batch.duration_seconds}秒）`}
          </Text>
        </Stack>
      </Paper>

      {batch.error_message && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="lg" title="エラー">
          {batch.error_message}
        </Alert>
      )}

      {details.length > 0 && (
        <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>対象</Table.Th>
                <Table.Th>結果</Table.Th>
                <Table.Th>理由</Table.Th>
                {hasPaymentImportRows && <Table.Th>再取り込み</Table.Th>}
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {details.map((detail, i) => (
                <Table.Tr key={i}>
                  <Table.Td>{detail.label}</Table.Td>
                  <Table.Td>{detail.ok ? '成功' : '失敗'}</Table.Td>
                  <Table.Td>{detail.reason ?? ''}</Table.Td>
                  {hasPaymentImportRows && (
                    <Table.Td>
                      {canRetry && detail.retryable && detail.row_id != null && (
                        <Button
                          size="xs"
                          variant="light"
                          leftSection={<RotateCcw size={14} />}
                          onClick={() => {
                            const rowId = detail.row_id
                            if (rowId != null) onRetry(rowId)
                          }}
                        >
                          再取り込み
                        </Button>
                      )}
                    </Table.Td>
                  )}
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Group>
        <Button
          component={Link}
          href="/batch_runs"
          variant="subtle"
          color="gray"
          leftSection={<ArrowLeft size={16} />}
        >
          バッチ一覧に戻る
        </Button>
        <Button variant="default" leftSection={<RefreshCw size={16} />} onClick={onRefresh}>
          更新
        </Button>
      </Group>
    </div>
  )
}
