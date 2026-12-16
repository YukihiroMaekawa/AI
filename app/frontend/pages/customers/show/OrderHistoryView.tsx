import { Link } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import PageTitle from '../../../components/PageTitle'
import { ScrollableTable, StatusBadge } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import type { CustomerDetail } from './types'

// 注文履歴（直近分）。注文番号から注文一覧の該当注文へ移動できる
export default function OrderHistoryView({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <Group justify="space-between" mb="md">
        <PageTitle>注文履歴</PageTitle>
        <Text size="sm" c="dimmed">
          全{formatNumber(customer.orders_total_count)}件中 直近{customer.orders.length}件
        </Text>
      </Group>
      {customer.orders.length === 0 ? (
        <Text c="dimmed" mb="lg">
          注文履歴はまだありません
        </Text>
      ) : (
        <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>販売用商品CD</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>金額（税込）</Table.Th>
                <Table.Th>ポイント</Table.Th>
                <Table.Th>配送予定日</Table.Th>
                <Table.Th>ステータス</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.orders.map((order) => (
                <Table.Tr key={order.id}>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/orders?order_number=${order.order_number}`}
                      size="xs"
                      variant="subtle"
                      px={0}
                    >
                      {order.order_number}
                    </Button>
                  </Table.Td>
                  <Table.Td>{order.product_label}</Table.Td>
                  <Table.Td>{formatNumber(order.quantity)}</Table.Td>
                  <Table.Td>
                    {order.total_amount === null
                      ? '未設定'
                      : `${formatNumber(order.total_amount)}円`}
                  </Table.Td>
                  <Table.Td>
                    使用 {formatNumber(order.used_points)}pt
                    <Text size="xs" c="dimmed">
                      付与 {formatNumber(order.earned_points)}pt
                    </Text>
                  </Table.Td>
                  <Table.Td>{order.delivery_date}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={order.status} label={order.status_label} />
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}
