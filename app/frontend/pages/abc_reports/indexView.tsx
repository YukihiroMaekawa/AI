import { Badge, Stack, Table, Text } from '@mantine/core'
import ReportPageView from '../../components/ReportPageView'
import type { Pagination } from '../../types'
import { ScrollableTable } from '../../components/ui'

export type AbcStorage = {
  warehouse_code: string
  warehouse_name: string
  location_code: string
  location_name: string
  location_priority: number
  shelf_code: string
  quantity: number
  label: string
}

export type AbcRow = {
  sku: string
  color: string | null
  size: string | null
  product_name: string
  shipped_quantity: number
  returned_quantity: number
  net_shipped_quantity: number
  share_percent: number
  cumulative_percent: number | null
  classification: string
  no_history: boolean
  storages: AbcStorage[]
  suggestion: string | null
  suggestion_label: string | null
}

// 分類・提案の色付け（判定はサーバー側の Reports::AbcAnalysis が決める）
const CLASS_COLORS: Record<string, string> = {
  A: 'red',
  B: 'orange',
  C: 'gray',
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない。
// 分類の閾値はサーバー（Reports::AbcAnalysis）が正で、props で受け取る
export default function AbcReportsIndexView({
  periodDays,
  periodOptions,
  aLimitPercent,
  bLimitPercent,
  rows,
  exportHref,
  onChangePeriod,
  pagination,
  onPageChange,
}: {
  periodDays: number
  periodOptions: number[]
  aLimitPercent: number
  bLimitPercent: number
  rows: AbcRow[]
  exportHref: string
  onChangePeriod: (value: string) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <ReportPageView
      title="ABC分析"
      description={`期間内の出荷数量（返品分を差し引き）が多い順にSKUを並べ、累計構成比でA（上位${aLimitPercent}%まで）・B（${bLimitPercent}%まで）・Cに分類します。ロケーションの優先順位（小さいほど出荷口に近い）をもとに、棚配置の移動提案も表示します`}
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
            <Table.Th style={{ minWidth: 110 }}>分類</Table.Th>
            <Table.Th>SKU</Table.Th>
            <Table.Th>商品名</Table.Th>
            <Table.Th>期間内出荷数（返品差引後）</Table.Th>
            <Table.Th>構成比</Table.Th>
            <Table.Th>累計構成比</Table.Th>
            <Table.Th>現在の保管場所</Table.Th>
            <Table.Th>移動提案</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.sku}>
              <Table.Td>
                <Stack gap={4} align="flex-start">
                  <Badge color={CLASS_COLORS[row.classification] ?? 'gray'} variant="light">
                    {row.classification}
                  </Badge>
                  {row.no_history && (
                    <Badge color="gray" variant="outline">
                      実績なし
                    </Badge>
                  )}
                </Stack>
              </Table.Td>
              <Table.Td>{row.sku}</Table.Td>
              <Table.Td>
                {row.product_name}
                {[row.color, row.size].filter(Boolean).length > 0 &&
                  `（${[row.color, row.size].filter(Boolean).join(' / ')}）`}
              </Table.Td>
              <Table.Td>{row.net_shipped_quantity}</Table.Td>
              <Table.Td>{row.share_percent}%</Table.Td>
              <Table.Td>
                {row.cumulative_percent === null ? '-' : `${row.cumulative_percent}%`}
              </Table.Td>
              <Table.Td>
                {row.storages.length === 0 ? (
                  <Text c="dimmed" size="sm">
                    在庫なし
                  </Text>
                ) : (
                  <Stack gap={2}>
                    {row.storages.map((storage) => (
                      <Text key={storage.label} size="sm">
                        {storage.label}
                      </Text>
                    ))}
                  </Stack>
                )}
              </Table.Td>
              <Table.Td>
                {row.suggestion_label ? (
                  <Text size="sm" c="orange.8">
                    {row.suggestion_label}
                  </Text>
                ) : (
                  '-'
                )}
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </ReportPageView>
  )
}
