import { Card, Table, Text, Title } from '@mantine/core'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import { percent, points } from './format'
import type { ExpiryRow } from './types'

// 現在残っているポイントの有効期限別残高
export default function ExpiryTableView({ expiryRows }: { expiryRows: ExpiryRow[] }) {
  return (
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
  )
}
