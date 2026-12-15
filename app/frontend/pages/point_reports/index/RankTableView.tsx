import { Card, Table, Title } from '@mantine/core'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import { percent, points } from './format'
import type { RankRow } from './types'

// 現在の顧客ランク分布
export default function RankTableView({ rankRows }: { rankRows: RankRow[] }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="md">
        顧客ランク分布
      </Title>
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>ランク</Table.Th>
            <Table.Th>還元率</Table.Th>
            <Table.Th>累計購入金額の下限</Table.Th>
            <Table.Th>顧客数</Table.Th>
            <Table.Th>顧客割合</Table.Th>
            <Table.Th>ポイント残高</Table.Th>
            <Table.Th>残高割合</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rankRows.map((row) => (
            <Table.Tr key={row.rank}>
              <Table.Td>{row.label}</Table.Td>
              <Table.Td>{row.point_rate_percent}%</Table.Td>
              <Table.Td>{formatNumber(row.min_cumulative_amount)}円</Table.Td>
              <Table.Td>{formatNumber(row.customer_count)}人</Table.Td>
              <Table.Td>{percent(row.customer_share_percent)}</Table.Td>
              <Table.Td>{points(row.point_balance)}</Table.Td>
              <Table.Td>{percent(row.share_percent)}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </Card>
  )
}
