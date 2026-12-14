import { Badge, Paper, Table, Text } from '@mantine/core'
import PageTitle from '../../../components/PageTitle'
import { ScrollableTable } from '../../../components/ui'
import { formatDateTime, formatNumber } from '../../../lib/format'
import type { CustomerDetail } from './types'

// ポイント履歴（台帳）
export default function PointHistoryView({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <PageTitle mb="md">ポイント履歴</PageTitle>
      {customer.point_transactions.length === 0 ? (
        <Text c="dimmed">ポイント履歴はまだありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>日時</Table.Th>
                <Table.Th>種別</Table.Th>
                <Table.Th>ポイント</Table.Th>
                <Table.Th>処理後残高</Table.Th>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>理由</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.point_transactions.map((transaction) => (
                <Table.Tr key={transaction.id}>
                  <Table.Td>{formatDateTime(transaction.created_at)}</Table.Td>
                  <Table.Td>
                    <Badge variant="light">{transaction.kind_label}</Badge>
                  </Table.Td>
                  <Table.Td>
                    {transaction.signed_points > 0 ? '+' : ''}
                    {formatNumber(transaction.signed_points)}pt
                  </Table.Td>
                  <Table.Td>{formatNumber(transaction.balance_after)}pt</Table.Td>
                  <Table.Td>{transaction.order_number || '-'}</Table.Td>
                  <Table.Td>{transaction.reason || '-'}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}
