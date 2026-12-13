import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Badge, Button, Card, Group, Paper, Stack, Table, Text } from '@mantine/core'
import Pager, { Pagination } from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import { formatDateTime, formatNumber } from '../../lib/format'
import type { Customer } from './indexView'

export type PointTransaction = {
  id: number
  kind: string
  kind_label: string
  points: number
  balance_after: number
  order_number: string
  created_at: string
}

export type CustomerDetail = Customer & { point_transactions: PointTransaction[] }
export type { Pagination }

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function CustomerShowView({
  customer,
  pagination,
  onPageChange,
}: {
  customer: CustomerDetail
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>
          {customer.code} {customer.name}
        </PageTitle>
        <Group gap="sm">
          <Button component={Link} href={`/customers/${customer.id}/edit`} variant="default">
            編集
          </Button>
          <Button component={Link} href="/customers" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Group>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="xs">
          <Text size="sm">住所: {customer.address || '-'}</Text>
          <Text size="sm">電話: {customer.phone || '-'}</Text>
          <Text size="sm">メール: {customer.email || '-'}</Text>
          <Text size="sm">注文件数: {formatNumber(customer.orders_count)}</Text>
          <Text size="lg" fw={700}>
            ポイント残高: {formatNumber(customer.point_balance)}pt
          </Text>
        </Stack>
      </Card>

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
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.point_transactions.map((transaction) => (
                <Table.Tr key={transaction.id}>
                  <Table.Td>{formatDateTime(transaction.created_at)}</Table.Td>
                  <Table.Td>
                    <Badge variant="light">{transaction.kind_label}</Badge>
                  </Table.Td>
                  <Table.Td>{formatNumber(transaction.points)}pt</Table.Td>
                  <Table.Td>{formatNumber(transaction.balance_after)}pt</Table.Td>
                  <Table.Td>{transaction.order_number}</Table.Td>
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
