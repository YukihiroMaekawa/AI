import { Badge, Table } from '@mantine/core'
import ReportPageView from '../../components/ReportPageView'
import type { Pagination } from '../../types'
import { ScrollableTable } from '../../components/ui'

export type StagnantStockRow = {
  sku: string
  color: string | null
  size: string | null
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
    <ReportPageView
      title="滞留在庫レポート"
      description="最終出荷から日数が経っている商品を表示します。出荷実績がない商品は商品登録日からの日数で判定します"
      exportHref={exportHref}
      selectorLabel="滞留とみなす日数"
      selectorValue={thresholdDays}
      selectorOptions={thresholdOptions}
      selectorOptionSuffix="日以上"
      onChangeSelector={onChangeThreshold}
      emptyMessage="滞留している商品はありません"
      isEmpty={rows.length === 0}
      pagination={pagination}
      onPageChange={onPageChange}
    >
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>SKU</Table.Th>
            <Table.Th>商品名</Table.Th>
            <Table.Th>総在庫</Table.Th>
            <Table.Th>引当可能数</Table.Th>
            <Table.Th>最終出荷日</Table.Th>
            <Table.Th>滞留日数</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.sku}>
              <Table.Td>{row.sku}</Table.Td>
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
    </ReportPageView>
  )
}
