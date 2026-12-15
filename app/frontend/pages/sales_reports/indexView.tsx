import { Alert, Button, Card, Group, SegmentedControl, Table, Text } from '@mantine/core'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import ReportPeriodFormView from '../../components/ReportPeriodFormView'
import { formatNumber } from '../../lib/format'
import { Download, TriangleAlert } from 'lucide-react'
import type { Pagination, ValueOption } from '../../types'

export type SalesRow = {
  key: string
  label: string
  sub_label: string | null
  quantity: number
  sale_amount_including_tax: number
  return_amount_including_tax: number
  amount_excluding_tax: number
  tax_amount: number
  amount_including_tax: number
}

function yen(value: number) {
  return `${formatNumber(value)}円`
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
export default function SalesReportsIndexView({
  formFrom,
  formTo,
  groupBy,
  groupLabel,
  granularity,
  showGranularity,
  groupingOptions,
  granularityOptions,
  rows,
  total,
  unpricedLineCount,
  exportHref,
  onFormFromChange,
  onFormToChange,
  onApplyPeriod,
  onChangeGroupBy,
  onChangeGranularity,
  pagination,
  onPageChange,
}: {
  formFrom: string
  formTo: string
  groupBy: string
  groupLabel: string
  granularity: string
  showGranularity: boolean
  groupingOptions: ValueOption[]
  granularityOptions: ValueOption[]
  rows: SalesRow[]
  total: SalesRow
  unpricedLineCount: number
  exportHref: string
  onFormFromChange: (value: string) => void
  onFormToChange: (value: string) => void
  onApplyPeriod: () => void
  onChangeGroupBy: (value: string) => void
  onChangeGranularity: (value: string) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>売上管理</PageTitle>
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
        注文の出荷完了時に計上した売上を集計します。返品分はマイナス計上され、金額は差し引き後の純額です
      </Text>

      {unpricedLineCount > 0 && (
        <Alert
          color="yellow"
          icon={<TriangleAlert size={16} />}
          title="価格未設定のため売上に計上されていない明細があります"
          mb="lg"
        >
          出荷完了した注文のうち、商品価格が未設定の明細が{unpricedLineCount}
          件あります。金額が確定しないため売上には含まれていません
        </Alert>
      )}

      <ReportPeriodFormView
        fromLabel="売上日（から）"
        toLabel="売上日（まで）"
        formFrom={formFrom}
        formTo={formTo}
        onFormFromChange={onFormFromChange}
        onFormToChange={onFormToChange}
        onApplyPeriod={onApplyPeriod}
      >
        <div>
          <Text size="sm" mb={4}>
            集計軸
          </Text>
          <SegmentedControl value={groupBy} onChange={onChangeGroupBy} data={groupingOptions} />
        </div>
        {showGranularity && (
          <div>
            <Text size="sm" mb={4}>
              粒度
            </Text>
            <SegmentedControl
              value={granularity}
              onChange={onChangeGranularity}
              data={granularityOptions}
            />
          </div>
        )}
      </ReportPeriodFormView>

      <Card withBorder radius="lg" padding="lg">
        {rows.length === 0 ? (
          <Text c="dimmed" size="sm">
            指定した期間の売上データがありません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>{groupLabel}</Table.Th>
                <Table.Th>数量</Table.Th>
                <Table.Th>売上（税込）</Table.Th>
                <Table.Th>返品（税込）</Table.Th>
                <Table.Th>税抜金額</Table.Th>
                <Table.Th>税額</Table.Th>
                <Table.Th>税込金額（純額）</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rows.map((row) => (
                <Table.Tr key={row.key}>
                  <Table.Td>
                    {row.label}
                    {row.sub_label && (
                      <Text c="dimmed" size="xs">
                        {row.sub_label}
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>{formatNumber(row.quantity)}</Table.Td>
                  <Table.Td>{yen(row.sale_amount_including_tax)}</Table.Td>
                  <Table.Td>{yen(row.return_amount_including_tax)}</Table.Td>
                  <Table.Td>{yen(row.amount_excluding_tax)}</Table.Td>
                  <Table.Td>{yen(row.tax_amount)}</Table.Td>
                  <Table.Td>{yen(row.amount_including_tax)}</Table.Td>
                </Table.Tr>
              ))}
              <Table.Tr style={{ fontWeight: 700 }}>
                <Table.Td>{total.label}</Table.Td>
                <Table.Td>{formatNumber(total.quantity)}</Table.Td>
                <Table.Td>{yen(total.sale_amount_including_tax)}</Table.Td>
                <Table.Td>{yen(total.return_amount_including_tax)}</Table.Td>
                <Table.Td>{yen(total.amount_excluding_tax)}</Table.Td>
                <Table.Td>{yen(total.tax_amount)}</Table.Td>
                <Table.Td>{yen(total.amount_including_tax)}</Table.Td>
              </Table.Tr>
            </Table.Tbody>
          </ScrollableTable>
        )}
      </Card>
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
