import { Link } from '@inertiajs/react'
import { Button, Card, Group, Table, Text } from '@mantine/core'
import { ArrowRight } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import type { StatusInfo } from '../../types'

export type RecentOrder = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
} & StatusInfo

// 直近の注文一覧
export function RecentOrdersCard({ recentOrders }: { recentOrders: RecentOrder[] }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Group justify="space-between" mb="sm">
        <Text fw={600}>直近の注文</Text>
        <Button
          component={Link}
          href="/orders"
          size="xs"
          variant="subtle"
          rightSection={<ArrowRight size={14} />}
        >
          すべて見る
        </Button>
      </Group>
      {recentOrders.length === 0 ? (
        <Text c="dimmed" size="sm">
          注文はまだありません
        </Text>
      ) : (
        <ScrollableTable highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>注文番号</Table.Th>
              <Table.Th>販売用商品CD</Table.Th>
              <Table.Th>個数</Table.Th>
              <Table.Th>出荷先</Table.Th>
              <Table.Th>配送予定日</Table.Th>
              <Table.Th>ステータス</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {recentOrders.map((order) => (
              <Table.Tr key={order.id}>
                <Table.Td>{order.order_number}</Table.Td>
                <Table.Td>{order.product_label}</Table.Td>
                <Table.Td>{order.quantity}</Table.Td>
                <Table.Td>{order.recipient_name}</Table.Td>
                <Table.Td>{order.delivery_date}</Table.Td>
                <Table.Td>
                  <StatusBadge status={order.status} label={order.status_label} />
                </Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      )}
    </Card>
  )
}
