import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import { Badge, Button, Card, Group, Table, Text } from '@mantine/core'
import { ArrowRight } from 'lucide-react'

export type LowStockAlert = {
  product_variant_id: number
  product_label: string
  unallocated_quantity: number
  low_stock_threshold: number
}

// 在庫アラート: 低在庫の判定はサーバーが行い、ここは表示だけ。
// 一覧はSKU順に上限件数までで、バッジは対象の総件数を出す
export function LowStockAlertCard({
  lowStockAlerts,
  lowStockAlertsTotal,
  lowStockAlertsHiddenCount,
}: {
  lowStockAlerts: LowStockAlert[]
  lowStockAlertsTotal: number
  lowStockAlertsHiddenCount: number
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Group justify="space-between" mb="sm">
        <Group gap="xs">
          <Text fw={600}>在庫アラート</Text>
          <Badge variant="light" color={lowStockAlertsTotal > 0 ? 'red' : 'gray'} radius="sm">
            {lowStockAlertsTotal} 件
          </Badge>
        </Group>
        <Button
          component={Link}
          href="/stocks"
          size="xs"
          variant="subtle"
          rightSection={<ArrowRight size={14} />}
        >
          在庫一覧を見る
        </Button>
      </Group>
      {lowStockAlerts.length === 0 ? (
        <Text c="dimmed" size="sm">
          在庫アラートはありません
        </Text>
      ) : (
        <ScrollableTable highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>SKU</Table.Th>
              <Table.Th>未引当数（全倉庫）</Table.Th>
              <Table.Th>下限数</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {lowStockAlerts.map((alert) => (
              <Table.Tr key={alert.product_variant_id}>
                <Table.Td>{alert.product_label}</Table.Td>
                <Table.Td>
                  <Text span c="red.7" fw={600}>
                    {alert.unallocated_quantity}
                  </Text>
                </Table.Td>
                <Table.Td>{alert.low_stock_threshold}</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      )}
      {lowStockAlertsHiddenCount > 0 && (
        <Text c="dimmed" size="sm" mt="sm">
          SKU順に {lowStockAlerts.length} 件を表示しています（他 {lowStockAlertsHiddenCount}{' '}
          件）。全件は在庫一覧で確認できます
        </Text>
      )}
    </Card>
  )
}
