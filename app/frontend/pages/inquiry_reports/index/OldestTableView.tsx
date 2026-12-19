import { Link } from '@inertiajs/react'
import { Card, Table, Text, Title } from '@mantine/core'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import type { OldestRow } from './types'

// 滞留の長い未対応（古い順）
export default function OldestTableView({ rows }: { rows: OldestRow[] }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="md">
        滞留の長い未対応
      </Title>
      {rows.length === 0 ? (
        <Text c="dimmed" size="sm">
          未対応の問い合わせはありません
        </Text>
      ) : (
        <ScrollableTable highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>件名</Table.Th>
              <Table.Th>分類</Table.Th>
              <Table.Th>受付日</Table.Th>
              <Table.Th>滞留日数</Table.Th>
              <Table.Th>発言数</Table.Th>
              <Table.Th>関連注文番号</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {rows.map((row) => (
              <Table.Tr key={row.id}>
                <Table.Td>
                  <Link href={`/inquiries/${row.id}`}>{row.subject}</Link>
                </Table.Td>
                <Table.Td>{row.category_label}</Table.Td>
                <Table.Td>{row.received_on}</Table.Td>
                <Table.Td>{formatNumber(row.age_days)}日</Table.Td>
                <Table.Td>{formatNumber(row.message_count)}件</Table.Td>
                <Table.Td>{row.order_number ?? '—'}</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      )}
    </Card>
  )
}
