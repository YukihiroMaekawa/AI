import { Badge, Group, Paper, Table, Text } from '@mantine/core'
import PageTitle from '../../../components/PageTitle'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import type { CustomerDetail } from './types'

// ポイント有効期限（付与単位のロット）。期限の早い順に表示し、
// 期限が近いロットにはバッジを付ける（判定はサーバー側）
export default function PointLotsView({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <Group justify="space-between" mb="md">
        <PageTitle>ポイント有効期限</PageTitle>
        <Text size="sm" c="dimmed">
          全{formatNumber(customer.point_lots_total_count)}件中 期限の早い順に
          {customer.point_lots.length}件
        </Text>
      </Group>
      {customer.point_lots.length === 0 ? (
        <Text c="dimmed" mb="lg">
          有効なポイントはありません
        </Text>
      ) : (
        <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>有効期限</Table.Th>
                <Table.Th>残りポイント</Table.Th>
                <Table.Th>付与ポイント</Table.Th>
                <Table.Th>種別</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.point_lots.map((lot) => (
                <Table.Tr key={lot.id}>
                  <Table.Td>
                    <Group gap="xs">
                      {lot.expires_on}
                      {lot.expiring_soon && (
                        <Badge variant="light" color="orange">
                          期限間近
                        </Badge>
                      )}
                    </Group>
                  </Table.Td>
                  <Table.Td>{formatNumber(lot.remaining_points)}pt</Table.Td>
                  <Table.Td>{formatNumber(lot.granted_points)}pt</Table.Td>
                  <Table.Td>{lot.source_label}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}
