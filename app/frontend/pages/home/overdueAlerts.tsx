import { Link } from '@inertiajs/react'
import { Badge, Button, Card, Grid, Group, Table, Text } from '@mantine/core'
import { ArrowRight } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import type { StatusInfo } from '../../types'

export type OverdueOrder = {
  id: number
  order_number: string
  delivery_date: string
  days_overdue: number
} & StatusInfo
export type OverdueInboundSchedule = {
  id: number
  schedule_number: string
  scheduled_date: string
  days_overdue: number
}

// 遅延アラート（注文・入庫予定）: 遅延の判定と日数はサーバーが算出して渡す。
// 一覧は遅延の大きい順に上限件数までで、バッジは対象の総件数を出す
export function OverdueAlerts({
  overdueOrders,
  overdueOrdersTotal,
  overdueOrdersHiddenCount,
  overdueInboundSchedules,
  overdueInboundSchedulesTotal,
  overdueInboundSchedulesHiddenCount,
}: {
  overdueOrders: OverdueOrder[]
  overdueOrdersTotal: number
  overdueOrdersHiddenCount: number
  overdueInboundSchedules: OverdueInboundSchedule[]
  overdueInboundSchedulesTotal: number
  overdueInboundSchedulesHiddenCount: number
}) {
  return (
    <Grid mb="lg">
      <Grid.Col span={{ base: 12, lg: 6 }}>
        <Card withBorder radius="lg" padding="lg" h="100%">
          <Group justify="space-between" mb="sm">
            <Group gap="xs">
              <Text fw={600}>遅延アラート（注文）</Text>
              <Badge variant="light" color={overdueOrdersTotal > 0 ? 'red' : 'gray'} radius="sm">
                {overdueOrdersTotal} 件
              </Badge>
            </Group>
            <Button
              component={Link}
              href="/orders"
              size="xs"
              variant="subtle"
              rightSection={<ArrowRight size={14} />}
            >
              注文一覧を見る
            </Button>
          </Group>
          {overdueOrders.length === 0 ? (
            <Text c="dimmed" size="sm">
              遅延している注文はありません
            </Text>
          ) : (
            <ScrollableTable highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>注文番号</Table.Th>
                  <Table.Th>配送予定日</Table.Th>
                  <Table.Th>遅延日数</Table.Th>
                  <Table.Th>ステータス</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {overdueOrders.map((order) => (
                  <Table.Tr key={order.id}>
                    <Table.Td>{order.order_number}</Table.Td>
                    <Table.Td>{order.delivery_date}</Table.Td>
                    <Table.Td>
                      <Text span c="red.7" fw={600}>
                        {order.days_overdue} 日
                      </Text>
                    </Table.Td>
                    <Table.Td>
                      <StatusBadge status={order.status} label={order.status_label} />
                    </Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </ScrollableTable>
          )}
          {overdueOrdersHiddenCount > 0 && (
            <Text c="dimmed" size="sm" mt="sm">
              遅延の大きい順に {overdueOrders.length} 件を表示しています（他{' '}
              {overdueOrdersHiddenCount} 件）。全件は注文一覧で確認できます
            </Text>
          )}
        </Card>
      </Grid.Col>
      <Grid.Col span={{ base: 12, lg: 6 }}>
        <Card withBorder radius="lg" padding="lg" h="100%">
          <Group justify="space-between" mb="sm">
            <Group gap="xs">
              <Text fw={600}>遅延アラート（入庫予定）</Text>
              <Badge
                variant="light"
                color={overdueInboundSchedulesTotal > 0 ? 'red' : 'gray'}
                radius="sm"
              >
                {overdueInboundSchedulesTotal} 件
              </Badge>
            </Group>
            <Button
              component={Link}
              href="/inbound_schedules"
              size="xs"
              variant="subtle"
              rightSection={<ArrowRight size={14} />}
            >
              入庫予定一覧を見る
            </Button>
          </Group>
          {overdueInboundSchedules.length === 0 ? (
            <Text c="dimmed" size="sm">
              遅延している入庫予定はありません
            </Text>
          ) : (
            <ScrollableTable highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>入庫予定番号</Table.Th>
                  <Table.Th>入庫予定日</Table.Th>
                  <Table.Th>遅延日数</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {overdueInboundSchedules.map((schedule) => (
                  <Table.Tr key={schedule.id}>
                    <Table.Td>{schedule.schedule_number}</Table.Td>
                    <Table.Td>{schedule.scheduled_date}</Table.Td>
                    <Table.Td>
                      <Text span c="red.7" fw={600}>
                        {schedule.days_overdue} 日
                      </Text>
                    </Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </ScrollableTable>
          )}
          {overdueInboundSchedulesHiddenCount > 0 && (
            <Text c="dimmed" size="sm" mt="sm">
              入庫予定日の古い順に {overdueInboundSchedules.length} 件を表示しています（他{' '}
              {overdueInboundSchedulesHiddenCount} 件）。全件は入庫予定一覧で確認できます
            </Text>
          )}
        </Card>
      </Grid.Col>
    </Grid>
  )
}
