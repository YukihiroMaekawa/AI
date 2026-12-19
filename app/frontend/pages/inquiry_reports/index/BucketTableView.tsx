import { Card, Table, Text, Title } from '@mantine/core'
import { ScrollableTable } from '../../../components/ui'
import { formatNumber } from '../../../lib/format'
import { percent } from './format'
import type { BucketRow } from './types'

// 区分ごとの件数と割合（発言数の分布・滞留日数の分布で共用）
export default function BucketTableView({
  title,
  note,
  rows,
}: {
  title: string
  note: string
  rows: BucketRow[]
}) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="xs">
        {title}
      </Title>
      <Text c="dimmed" size="sm" mb="md">
        {note}
      </Text>
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>区分</Table.Th>
            <Table.Th>件数</Table.Th>
            <Table.Th>割合</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.key}>
              <Table.Td>{row.label}</Table.Td>
              <Table.Td>{formatNumber(row.count)}件</Table.Td>
              <Table.Td>{percent(row.share_percent)}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </Card>
  )
}
