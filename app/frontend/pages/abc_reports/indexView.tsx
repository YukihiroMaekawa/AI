import { Badge, Button, Card, Group, SegmentedControl, Stack, Table, Text } from '@mantine/core'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { Pagination } from '../../types'
import { Download } from 'lucide-react'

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
  product_code: string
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

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
export default function AbcReportsIndexView({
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
  rows: AbcRow[]
  exportHref: string
  onChangePeriod: (value: string) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>ABC分析</PageTitle>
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
        期間内の出荷数量（返品分を差し引き）が多い順に商品を並べ、累計構成比でA（上位70%まで）・B（90%まで）・Cに分類します。ロケーションの優先順位（小さいほど出荷口に近い）をもとに、棚配置の移動提案も表示します
      </Text>

      <Group mb="md">
        <Text size="sm">算出期間</Text>
        <SegmentedControl
          value={String(periodDays)}
          onChange={onChangePeriod}
          data={periodOptions.map((days) => ({ value: String(days), label: `${days}日` }))}
        />
      </Group>

      <Card withBorder radius="lg" padding="lg">
        {rows.length === 0 ? (
          <Text c="dimmed" size="sm">
            商品が登録されていません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th style={{ minWidth: 110 }}>分類</Table.Th>
                <Table.Th>商品コード</Table.Th>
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
                <Table.Tr key={row.product_code}>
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
                  <Table.Td>{row.product_code}</Table.Td>
                  <Table.Td>{row.product_name}</Table.Td>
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
        )}
      </Card>
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
