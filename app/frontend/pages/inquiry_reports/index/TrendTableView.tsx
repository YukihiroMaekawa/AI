import { Card, Table, Text, Title } from '@mantine/core'
import Pager from '../../../components/Pager'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import type { TrendRow } from './types'
import type { Pagination, ValueOption } from '../../../types'

// 受付件数の推移（日別／月別、分類別の内訳つき）
export default function TrendTableView({
  rows,
  categories,
  pagination,
  onPageChange,
}: {
  rows: TrendRow[]
  categories: ValueOption[]
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="md">
        受付件数の推移
      </Title>
      {rows.length === 0 ? (
        <Text c="dimmed" size="sm">
          指定した期間の問い合わせがありません
        </Text>
      ) : (
        <ScrollableTable highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>期間</Table.Th>
              <Table.Th>合計</Table.Th>
              {categories.map((category) => (
                <Table.Th key={category.value}>{category.label}</Table.Th>
              ))}
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {rows.map((row) => (
              <Table.Tr key={row.key}>
                <Table.Td>{row.label}</Table.Td>
                <Table.Td>{formatNumber(row.total_count)}件</Table.Td>
                {categories.map((category) => (
                  <Table.Td key={category.value}>
                    {formatNumber(row.category_counts[category.value] ?? 0)}件
                  </Table.Td>
                ))}
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      )}
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </Card>
  )
}
