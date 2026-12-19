import { Card, Table, Text, Title } from '@mantine/core'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import { averageCount, hours, percent } from './format'
import type { CategoryRow } from './types'

// 分類別の件数・完了率・対応時間・発言数・注文紐付け
export default function CategoryTableView({ rows }: { rows: CategoryRow[] }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="xs">
        分類別
      </Title>
      <Text c="dimmed" size="sm" mb="md">
        対応時間は受付から完了までの時間です（完了した問い合わせが対象）
      </Text>
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>分類</Table.Th>
            <Table.Th>件数</Table.Th>
            <Table.Th>割合</Table.Th>
            <Table.Th>完了</Table.Th>
            <Table.Th>完了率</Table.Th>
            <Table.Th>平均対応時間</Table.Th>
            <Table.Th>中央値</Table.Th>
            <Table.Th>最長</Table.Th>
            <Table.Th>平均発言数</Table.Th>
            <Table.Th>注文紐付け</Table.Th>
            <Table.Th>注文紐付け率</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.key}>
              <Table.Td>{row.label}</Table.Td>
              <Table.Td>{formatNumber(row.count)}件</Table.Td>
              <Table.Td>{percent(row.share_percent)}</Table.Td>
              <Table.Td>{formatNumber(row.completed_count)}件</Table.Td>
              <Table.Td>{percent(row.completion_rate_percent)}</Table.Td>
              <Table.Td>{hours(row.average_response_hours)}</Table.Td>
              <Table.Td>{hours(row.median_response_hours)}</Table.Td>
              <Table.Td>{hours(row.max_response_hours)}</Table.Td>
              <Table.Td>{averageCount(row.average_message_count)}</Table.Td>
              <Table.Td>{formatNumber(row.order_linked_count)}件</Table.Td>
              <Table.Td>{percent(row.order_linked_rate_percent)}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </Card>
  )
}
