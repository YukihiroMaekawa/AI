import { Badge, Table } from '@mantine/core'
import ReportPageView from '../../components/ReportPageView'
import type { Pagination } from '../../types'
import { ScrollableTable } from '../../components/ui'

export type StockDaysRow = {
  product_code: string
  product_name: string
  total_quantity: number
  allocatable_quantity: number
  shipped_quantity: number
  returned_quantity: number
  net_shipped_quantity: number
  daily_shipment_quantity: number
  stock_days: number | null
  warning_level: string
  warning_label: string
}

// 警告区分の色付け（区分の判定はサーバー側の Reports::StockDaysReport が決める）
const WARNING_COLORS: Record<string, string> = {
  critical: 'red',
  warning: 'orange',
  normal: 'teal',
  no_history: 'gray',
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
export default function StockDaysReportsIndexView({
  periodDays,
  periodOptions,
  rows,
  exportHref,
  onChangePeriod,
  pagination,
  onPageChange,
}: {
  periodDays: number
  periodOptions: number[]
  rows: StockDaysRow[]
  exportHref: string
  onChangePeriod: (value: string) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <ReportPageView
      title="在庫日数レポート"
      description="商品ごとに、今の引当可能数が何日持つかを表示します。1日あたり出荷量は選択した期間の出荷実績（返品分を差し引き）から算出します"
      exportHref={exportHref}
      selectorLabel="算出期間"
      selectorValue={periodDays}
      selectorOptions={periodOptions}
      selectorOptionSuffix="日"
      onChangeSelector={onChangePeriod}
      emptyMessage="商品が登録されていません"
      isEmpty={rows.length === 0}
      pagination={pagination}
      onPageChange={onPageChange}
    >
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>商品コード</Table.Th>
            <Table.Th>商品名</Table.Th>
            <Table.Th>総在庫</Table.Th>
            <Table.Th>引当可能数</Table.Th>
            <Table.Th>期間内出荷数（返品差引後）</Table.Th>
            <Table.Th>1日あたり出荷量</Table.Th>
            <Table.Th>在庫日数</Table.Th>
            <Table.Th>状態</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.product_code}>
              <Table.Td>{row.product_code}</Table.Td>
              <Table.Td>{row.product_name}</Table.Td>
              <Table.Td>{row.total_quantity}</Table.Td>
              <Table.Td>{row.allocatable_quantity}</Table.Td>
              <Table.Td>{row.net_shipped_quantity}</Table.Td>
              <Table.Td>
                {row.warning_level === 'no_history' ? '-' : row.daily_shipment_quantity}
              </Table.Td>
              <Table.Td>{row.stock_days === null ? '実績なし' : `${row.stock_days}日`}</Table.Td>
              <Table.Td>
                <Badge color={WARNING_COLORS[row.warning_level] ?? 'gray'} variant="light">
                  {row.warning_label}
                </Badge>
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </ReportPageView>
  )
}
