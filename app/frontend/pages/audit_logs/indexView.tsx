import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Badge, NativeSelect, Paper, Table, Text, TextInput } from '@mantine/core'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ValueOption } from '../../types'

export type AuditLogChange = {
  field: string
  field_label: string
  before: unknown
  after: unknown
}

export type AuditLogEntry = {
  id: number
  occurred_at: string | null
  channel: string
  channel_label: string
  feature: string
  feature_label: string
  action: string
  action_label: string
  subject_label: string | null
  ip_address: string | null
  user_label: string | null
  result: string
  result_label: string
  status_code: number | null
  changes: AuditLogChange[]
  batch_run_id: number | null
  error: string | null
}

export type AuditLogFilters = {
  date_from: string
  date_to: string
  feature: string
  channel: string
}

function formatValue(value: unknown): string {
  if (value === null || value === undefined) return '-'
  if (typeof value === 'boolean') return value ? 'はい' : 'いいえ'
  if (Array.isArray(value)) return value.join(', ')
  return String(value)
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function AuditLogsIndexView({
  logs,
  pagination,
  featureOptions,
  channelOptions,
  form,
  onFormChange,
  onSearch,
  onPageChange,
}: {
  logs: AuditLogEntry[]
  pagination: Pagination
  featureOptions: ValueOption[]
  channelOptions: ValueOption[]
  form: AuditLogFilters
  onFormChange: (form: AuditLogFilters) => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">監査ログ</PageTitle>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="日付（から）"
          type="date"
          value={form.date_from}
          onChange={(e) => onFormChange({ ...form, date_from: e.target.value })}
        />
        <TextInput
          label="日付（まで）"
          type="date"
          value={form.date_to}
          onChange={(e) => onFormChange({ ...form, date_to: e.target.value })}
        />
        <NativeSelect
          label="機能"
          value={form.feature}
          onChange={(e) => onFormChange({ ...form, feature: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...featureOptions]}
        />
        <NativeSelect
          label="経路"
          value={form.channel}
          onChange={(e) => onFormChange({ ...form, channel: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...channelOptions]}
        />
      </SearchPanel>

      {logs.length === 0 ? (
        <Text c="dimmed">該当する監査ログがありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>日時</Table.Th>
                <Table.Th>経路</Table.Th>
                <Table.Th>機能</Table.Th>
                <Table.Th>操作</Table.Th>
                <Table.Th>対象</Table.Th>
                <Table.Th>操作ユーザー</Table.Th>
                <Table.Th>IPアドレス</Table.Th>
                <Table.Th>結果</Table.Th>
                <Table.Th>変更内容</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {logs.map((log) => (
                <Table.Tr key={log.id}>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>{log.occurred_at}</Table.Td>
                  <Table.Td>{log.channel_label}</Table.Td>
                  <Table.Td>{log.feature_label}</Table.Td>
                  <Table.Td>{log.action_label}</Table.Td>
                  <Table.Td>
                    {log.subject_label ?? '-'}
                    {log.batch_run_id != null && (
                      <Text size="xs">
                        <Link href={`/batch_runs/${log.batch_run_id}`}>
                          バッチ #{log.batch_run_id}
                        </Link>
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>{log.user_label ?? '-'}</Table.Td>
                  <Table.Td>{log.ip_address ?? '-'}</Table.Td>
                  <Table.Td>
                    <Badge
                      color={log.result === 'success' ? 'teal' : 'red'}
                      variant="light"
                      radius="xl"
                    >
                      {log.result_label}
                    </Badge>
                    {log.error && (
                      <Text size="xs" c="red">
                        {log.error}
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>
                    {log.changes.length === 0 ? (
                      '-'
                    ) : (
                      <div>
                        {log.changes.map((change) => (
                          <Text key={change.field} size="xs">
                            {change.field_label}: {formatValue(change.before)} →{' '}
                            {formatValue(change.after)}
                          </Text>
                        ))}
                      </div>
                    )}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
