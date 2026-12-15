import { Card, Table, Text, Title } from '@mantine/core'
import Pager from '../../../components/Pager'
import { ScrollableTable } from '../../../components/ui'
import { percent, points, signedPoints } from './format'
import type { MovementRow } from './types'
import type { Pagination } from '../../../types'

function MovementCells({ row }: { row: MovementRow }) {
  return (
    <>
      <Table.Td>{points(row.earned_points)}</Table.Td>
      <Table.Td>{points(row.redeemed_points)}</Table.Td>
      <Table.Td>{points(row.refunded_points)}</Table.Td>
      <Table.Td>{points(row.expired_points)}</Table.Td>
      <Table.Td>{points(row.revoked_points)}</Table.Td>
      <Table.Td>{points(row.revocation_restored_points)}</Table.Td>
      <Table.Td>{points(row.manual_increase_points)}</Table.Td>
      <Table.Td>{points(row.manual_decrease_points)}</Table.Td>
      <Table.Td>{signedPoints(row.manual_net_points)}</Table.Td>
      <Table.Td>{signedPoints(row.net_change_points)}</Table.Td>
      <Table.Td>{percent(row.expiry_rate_percent)}</Table.Td>
    </>
  )
}

// 指定期間の台帳増減（日別／月別）と合計
export default function MovementTableView({
  movementRows,
  movementTotal,
  pagination,
  onPageChange,
}: {
  movementRows: MovementRow[]
  movementTotal: MovementRow
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="xs">
        期間中の増減
      </Title>
      <Text c="dimmed" size="sm" mb="md">
        失効率は、失効ポイントを付与・返還・手動追加・付与取消の復元の合計で割った割合です
      </Text>
      {movementRows.length === 0 ? (
        <Text c="dimmed" size="sm">
          指定した期間のポイント履歴がありません
        </Text>
      ) : (
        <ScrollableTable highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>期間</Table.Th>
              <Table.Th>付与</Table.Th>
              <Table.Th>利用</Table.Th>
              <Table.Th>返還</Table.Th>
              <Table.Th>失効</Table.Th>
              <Table.Th>付与取消</Table.Th>
              <Table.Th>付与取消の復元</Table.Th>
              <Table.Th>手動追加</Table.Th>
              <Table.Th>手動削減</Table.Th>
              <Table.Th>手動増減（純額）</Table.Th>
              <Table.Th>増減（純額）</Table.Th>
              <Table.Th>失効率</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {movementRows.map((row) => (
              <Table.Tr key={row.key}>
                <Table.Td>{row.label}</Table.Td>
                <MovementCells row={row} />
              </Table.Tr>
            ))}
            <Table.Tr style={{ fontWeight: 700 }}>
              <Table.Td>{movementTotal.label}</Table.Td>
              <MovementCells row={movementTotal} />
            </Table.Tr>
          </Table.Tbody>
        </ScrollableTable>
      )}
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </Card>
  )
}
