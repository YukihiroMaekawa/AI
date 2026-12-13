import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import { Badge, Button, Card, Group, Table, Text } from '@mantine/core'
import { ArrowRight } from 'lucide-react'

export type ExpiryAlert = {
  id: number
  product_label: string
  warehouse_label: string
  location_label: string
  shelf_code: string
  lot_number: string | null
  expiry_date: string
  days_until_expiry: number
  quantity: number
  allocated_quantity: number
  expired_quantity: number
}

// 期限接近アラート: 対象の判定と残り日数はサーバーが算出して渡し、
// ここは表示だけ（期限切れは残り日数が負数で届く）。
// 一覧は期限の早い順に上限件数までで、バッジは対象の総件数を出す
export function ExpiryAlertCard({
  expiryAlerts,
  expiryAlertsTotal,
  expiryAlertsHiddenCount,
}: {
  expiryAlerts: ExpiryAlert[]
  expiryAlertsTotal: number
  expiryAlertsHiddenCount: number
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Group justify="space-between" mb="sm">
        <Group gap="xs">
          <Text fw={600}>期限接近アラート</Text>
          <Badge variant="light" color={expiryAlertsTotal > 0 ? 'red' : 'gray'} radius="sm">
            {expiryAlertsTotal} 件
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
      {expiryAlerts.length === 0 ? (
        <Text c="dimmed" size="sm">
          期限が近づいている在庫はありません
        </Text>
      ) : (
        <ScrollableTable highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>商品</Table.Th>
              <Table.Th>保管場所</Table.Th>
              <Table.Th>ロット番号</Table.Th>
              <Table.Th>賞味期限</Table.Th>
              <Table.Th>残り日数</Table.Th>
              <Table.Th>数量</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {expiryAlerts.map((alert) => (
              <Table.Tr key={alert.id}>
                <Table.Td>{alert.product_label}</Table.Td>
                <Table.Td>
                  {alert.warehouse_label} / {alert.location_label} / 棚{alert.shelf_code}
                </Table.Td>
                <Table.Td>{alert.lot_number ?? '-'}</Table.Td>
                <Table.Td>{alert.expiry_date}</Table.Td>
                <Table.Td>
                  {alert.days_until_expiry < 0 ? (
                    <Text span c="red.7" fw={600}>
                      期限切れ（{-alert.days_until_expiry} 日超過）
                    </Text>
                  ) : alert.days_until_expiry === 0 ? (
                    <Text span c="red.7" fw={600}>
                      当日期限
                    </Text>
                  ) : (
                    <Text span c="orange.7" fw={600}>
                      あと {alert.days_until_expiry} 日
                    </Text>
                  )}
                </Table.Td>
                <Table.Td>
                  {alert.quantity}
                  {(alert.allocated_quantity > 0 || alert.expired_quantity > 0) && (
                    <Text span c="dimmed" size="sm">
                      {' '}
                      （
                      {[
                        alert.allocated_quantity > 0
                          ? `引当済み ${alert.allocated_quantity}`
                          : null,
                        alert.expired_quantity > 0 ? `期限切れ ${alert.expired_quantity}` : null,
                      ]
                        .filter(Boolean)
                        .join(' / ')}
                      ）
                    </Text>
                  )}
                </Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      )}
      {expiryAlertsHiddenCount > 0 && (
        <Text c="dimmed" size="sm" mt="sm">
          期限の早い順に {expiryAlerts.length} 件を表示しています（他 {expiryAlertsHiddenCount}{' '}
          件）。全件は在庫一覧で確認できます
        </Text>
      )}
    </Card>
  )
}
