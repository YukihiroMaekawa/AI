import { Button, Card, Group, Table, Text } from '@mantine/core'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import ReportPeriodFormView from '../../components/ReportPeriodFormView'
import { formatNumber } from '../../lib/format'
import { Download } from 'lucide-react'
import type { Pagination } from '../../types'

export type ShipmentRow = {
  key: string
  date: string | null
  carrier: string | null
  carrier_label: string
  order_count: number
  amount_including_tax: number
}

function yen(value: number) {
  return `${formatNumber(value)}円`
}

// プレゼンテーションコンポーネント: props だけで描画し、判定や集計はしない
export default function ShipmentReportsIndexView({
  formFrom,
  formTo,
  rows,
  total,
  pagination,
  exportHref,
  onFormFromChange,
  onFormToChange,
  onApplyPeriod,
  onPageChange,
}: {
  formFrom: string
  formTo: string
  rows: ShipmentRow[]
  total: ShipmentRow
  pagination: Pagination
  exportHref: string
  onFormFromChange: (value: string) => void
  onFormToChange: (value: string) => void
  onApplyPeriod: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>出荷レポート</PageTitle>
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
        出荷が完了した注文を、出荷完了日・配送業者別に集計します。金額は税込で、返品分は含めません
      </Text>

      <ReportPeriodFormView
        fromLabel="出荷日（から）"
        toLabel="出荷日（まで）"
        formFrom={formFrom}
        formTo={formTo}
        onFormFromChange={onFormFromChange}
        onFormToChange={onFormToChange}
        onApplyPeriod={onApplyPeriod}
      />

      <Card withBorder radius="lg" padding="lg">
        {rows.length === 0 ? (
          <Text c="dimmed" size="sm">
            指定した期間の出荷データがありません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>出荷日</Table.Th>
                <Table.Th>配送業者</Table.Th>
                <Table.Th>出荷件数</Table.Th>
                <Table.Th>金額（税込）</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rows.map((row) => (
                <Table.Tr key={row.key}>
                  <Table.Td>{row.date?.replaceAll('-', '/')}</Table.Td>
                  <Table.Td>{row.carrier_label}</Table.Td>
                  <Table.Td>{formatNumber(row.order_count)}</Table.Td>
                  <Table.Td>{yen(row.amount_including_tax)}</Table.Td>
                </Table.Tr>
              ))}
              <Table.Tr style={{ fontWeight: 700 }}>
                <Table.Td colSpan={2}>{total.carrier_label}</Table.Td>
                <Table.Td>{formatNumber(total.order_count)}</Table.Td>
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
