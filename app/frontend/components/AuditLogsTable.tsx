import { Link } from '@inertiajs/react'
import { Badge, Paper, Table, Text } from '@mantine/core'
import { ScrollableTable } from './ui'
import type { AuditLogEntry } from '../pages/audit_logs/indexView'

function formatValue(value: unknown): string {
  if (value === null || value === undefined) return '-'
  if (typeof value === 'boolean') return value ? 'はい' : 'いいえ'
  if (Array.isArray(value)) return value.join(', ')
  return String(value)
}

export default function AuditLogsTable({ logs }: { logs: AuditLogEntry[] }) {
  if (logs.length === 0) return <Text c="dimmed">該当する監査ログがありません</Text>

  return (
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
                    <Link href={`/batch_runs/${log.batch_run_id}`}>バッチ #{log.batch_run_id}</Link>
                  </Text>
                )}
              </Table.Td>
              <Table.Td>{log.user_label ?? '-'}</Table.Td>
              <Table.Td>{log.ip_address ?? '-'}</Table.Td>
              <Table.Td>
                <Badge color={log.result_color} variant="light" radius="xl">
                  {log.result_label}
                </Badge>
                {log.error && (
                  <Text size="xs" c="red">
                    {log.error}
                  </Text>
                )}
              </Table.Td>
              <Table.Td>
                {log.changes.length === 0
                  ? '-'
                  : log.changes.map((change) => (
                      <Text key={change.field} size="xs">
                        {change.field_label}: {formatValue(change.before)} →{' '}
                        {formatValue(change.after)}
                      </Text>
                    ))}
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </Paper>
  )
}
