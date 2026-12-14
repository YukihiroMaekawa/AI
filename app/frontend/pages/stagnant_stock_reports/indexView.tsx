import { Badge, Button, Card, Group, SegmentedControl, Table, Text } from '@mantine/core'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { Pagination } from '../../types'
import { Download } from 'lucide-react'

export type StagnantStockRow = {
  product_code: string
  product_name: string
  total_quantity: number
  allocatable_quantity: number
  last_shipped_on: string | null
  stagnant_days: number
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
export default function StagnantStockReportsIndexView({
  thresholdDays,
  thresholdOptions,
  rows,
  exportHref,
  onChangeThreshold,
  pagination,
  onPageChange,
}: {
  thresholdDays: number
  thresholdOptions: number[]
  rows: StagnantStockRow[]
  exportHref: string
  onChangeThreshold: (value: string) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>滞留在庫レポート</PageTitle>
        <Button
          component="a"
          href={exportHref}
          variant="default"
          leftSection={<Download size={16} />}
        >
          CSVダウンロード
        </Button>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        最終出荷から日数が経っている商品を表示します。出荷実績がない商品は商品登録日からの日数で判定します
      </Text>

      <Group mb="md">
        <Text size="sm">滞留とみなす日数</Text>
        <SegmentedControl
          value={String(thresholdDays)}
          onChange={onChangeThreshold}
          data={thresholdOptions.map((days) => ({ value: String(days), label: `${days}日以上` }))}
        />
      </Group>

      <Card withBorder radius="lg" padding="lg">
        {rows.length === 0 ? (
          <Text c="dimmed" size="sm">
            滞留している商品はありません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>商品コード</Table.Th>
                <Table.Th>商品名</Table.Th>
                <Table.Th>総在庫</Table.Th>
                <Table.Th>引当可能数</Table.Th>
                <Table.Th>最終出荷日</Table.Th>
                <Table.Th>滞留日数</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rows.map((row) => (
                <Table.Tr key={row.product_code}>
                  <Table.Td>{row.product_code}</Table.Td>
                  <Table.Td>{row.product_name}</Table.Td>
                  <Table.Td>{row.total_quantity}</Table.Td>
                  <Table.Td>{row.allocatable_quantity}</Table.Td>
                  <Table.Td>
                    {row.last_shipped_on === null ? (
                      <Badge color="gray" variant="light">
                        実績なし
                      </Badge>
                    ) : (
                      row.last_shipped_on
                    )}
                  </Table.Td>
                  <Table.Td>{row.stagnant_days}日</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        )}
      </Card>
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
