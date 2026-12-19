import { Button, Card, Group, Stack, Table, Text } from '@mantine/core'
import { Download } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import ReportPeriodFormView from '../../components/ReportPeriodFormView'
import { ScrollableTable } from '../../components/ui'
import { formatNumber } from '../../lib/format'
import type { Pagination } from '../../types'

export type ReturnSummary = {
  return_count: number
  amount_including_tax: number
}

export type ReasonRow = {
  key: string
  label: string
  count: number
  amount_including_tax: number
  share_percent: number
}

export type ProductRow = {
  key: string
  product_name: string
  sku: string
  count: number
  amount_including_tax: number
}

function yen(value: number) {
  return `${formatNumber(value)}円`
}

export default function ReturnReasonReportsIndexView({
  formFrom,
  formTo,
  summary,
  reasonRows,
  productRows,
  pagination,
  exportHref,
  onFormFromChange,
  onFormToChange,
  onApplyPeriod,
  onPageChange,
}: {
  formFrom: string
  formTo: string
  summary: ReturnSummary
  reasonRows: ReasonRow[]
  productRows: ProductRow[]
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
        <PageTitle>返品理由集計</PageTitle>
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
        返品登録日を基準に、理由別・商品別の件数と税込金額を集計します
      </Text>

      <ReportPeriodFormView
        fromLabel="返品登録日（から）"
        toLabel="返品登録日（まで）"
        formFrom={formFrom}
        formTo={formTo}
        onFormFromChange={onFormFromChange}
        onFormToChange={onFormToChange}
        onApplyPeriod={onApplyPeriod}
      />

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Group gap="xl">
          <div>
            <Text c="dimmed" size="sm">
              返品件数
            </Text>
            <Text fw={700}>{formatNumber(summary.return_count)}件</Text>
          </div>
          <div>
            <Text c="dimmed" size="sm">
              返品金額（税込）
            </Text>
            <Text fw={700}>{yen(summary.amount_including_tax)}</Text>
          </div>
        </Group>
      </Card>

      <Stack gap="lg">
        <Card withBorder radius="lg" padding="lg">
          <Text fw={600} mb="sm">
            理由別
          </Text>
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>返品理由</Table.Th>
                <Table.Th>件数</Table.Th>
                <Table.Th>金額（税込）</Table.Th>
                <Table.Th>割合</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {reasonRows.map((row) => (
                <Table.Tr key={row.key}>
                  <Table.Td>{row.label}</Table.Td>
                  <Table.Td>{formatNumber(row.count)}</Table.Td>
                  <Table.Td>{yen(row.amount_including_tax)}</Table.Td>
                  <Table.Td>{row.share_percent}%</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Card>

        <Card withBorder radius="lg" padding="lg">
          <Text fw={600} mb="sm">
            商品別
          </Text>
          {productRows.length === 0 ? (
            <Text c="dimmed" size="sm">
              指定した期間の返品商品データがありません
            </Text>
          ) : (
            <ScrollableTable highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>商品名</Table.Th>
                  <Table.Th>SKU</Table.Th>
                  <Table.Th>件数</Table.Th>
                  <Table.Th>金額（税込）</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {productRows.map((row) => (
                  <Table.Tr key={row.key}>
                    <Table.Td>{row.product_name}</Table.Td>
                    <Table.Td>{row.sku}</Table.Td>
                    <Table.Td>{formatNumber(row.count)}</Table.Td>
                    <Table.Td>{yen(row.amount_including_tax)}</Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </ScrollableTable>
          )}
          <Pager pagination={pagination} onPageChange={onPageChange} />
        </Card>
      </Stack>
    </div>
  )
}
