import { Link } from '@inertiajs/react'
import { Badge, Button, Checkbox, Group, Table, Text } from '@mantine/core'
import ReportPageView from '../../components/ReportPageView'
import type { Pagination } from '../../types'
import { ScrollableTable } from '../../components/ui'

type HistoricalDay = { date: string; quantity: number }
type HistoricalWeek = { label: string; quantity: number }

export type DemandForecastRow = {
  sku: string
  product_name: string
  color: string | null
  size: string | null
  current_stock: number
  allocatable_stock: number
  sales_quantity: number | null
  daily_average: number | null
  forecast_demand: number | null
  shortage: boolean
  shortage_label: string
  shortage_color: string
  order_quantity: number | null
  has_history: boolean
  daily_history: HistoricalDay[]
  weekly_history: HistoricalWeek[]
}

export default function DemandForecastIndexView({
  periodDays,
  periodOptions,
  shortageOnly,
  shortageFilterLabel,
  emptyMessage,
  shortageLabels,
  historyFrom,
  historyTo,
  rows,
  exportHref,
  onChangePeriod,
  onChangeShortageOnly,
  canCreateSuggestions,
  pagination,
  onPageChange,
}: {
  periodDays: number
  periodOptions: { value: number; label: string }[]
  shortageOnly: boolean
  shortageFilterLabel: string
  emptyMessage: string
  shortageLabels: Record<string, string>
  historyFrom: string
  historyTo: string
  rows: DemandForecastRow[]
  exportHref: string
  onChangePeriod: (value: string) => void
  onChangeShortageOnly: (value: boolean) => void
  canCreateSuggestions: boolean
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  const weekLabels = rows[0]?.weekly_history.map((week) => week.label) ?? []

  return (
    <ReportPageView
      title="需要予測"
      description={`直近28日（${historyFrom}〜${historyTo}）の日別売上数量から、SKUごとの需要と発注目安を算出します。実績なしの商品は予測しません。`}
      exportHref={exportHref}
      selectorLabel="予測期間"
      selectorValue={periodDays}
      selectorOptions={periodOptions}
      onChangeSelector={onChangePeriod}
      emptyMessage={emptyMessage}
      isEmpty={rows.length === 0}
      pagination={pagination}
      onPageChange={onPageChange}
      filterControl={
        <Group mb="md">
          <Checkbox
            label={shortageFilterLabel}
            checked={shortageOnly}
            onChange={(event) => onChangeShortageOnly(event.currentTarget.checked)}
          />
          {canCreateSuggestions && (
            <Button
              component={Link}
              href={`/purchase_order_suggestions?period_days=${periodDays}`}
              variant="light"
            >
              発注書の下書きを提案
            </Button>
          )}
        </Group>
      }
    >
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>SKU</Table.Th>
            <Table.Th>商品名</Table.Th>
            <Table.Th>総在庫</Table.Th>
            <Table.Th>引当可能数</Table.Th>
            <Table.Th>予測需要</Table.Th>
            <Table.Th>不足見込み</Table.Th>
            <Table.Th>発注目安</Table.Th>
            <Table.Th>日別実績</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.sku}>
              <Table.Td>{row.sku}</Table.Td>
              <Table.Td>{row.product_name}</Table.Td>
              <Table.Td>{row.current_stock}</Table.Td>
              <Table.Td>{row.allocatable_stock}</Table.Td>
              <Table.Td>
                {row.has_history ? `${row.forecast_demand}個` : shortageLabels.no_history}
              </Table.Td>
              <Table.Td>
                <Badge color={row.shortage_color} variant="light">
                  {row.shortage_label}
                </Badge>
              </Table.Td>
              <Table.Td>
                {row.has_history ? `${row.order_quantity}個` : shortageLabels.no_history}
              </Table.Td>
              <Table.Td>
                {row.has_history ? (
                  <details>
                    <summary>日別を表示</summary>
                    <Group gap="xs" mt="xs">
                      {row.daily_history.map((day) => (
                        <Text key={day.date} size="xs" c="dimmed">
                          {day.date.slice(5)}: {day.quantity}
                        </Text>
                      ))}
                    </Group>
                  </details>
                ) : (
                  shortageLabels.no_history
                )}
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
      <Text fw={600} mt="lg" mb="xs">
        週別売上実績
      </Text>
      <ScrollableTable highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>SKU</Table.Th>
            {weekLabels.map((label) => (
              <Table.Th key={label}>{label}</Table.Th>
            ))}
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.sku}>
              <Table.Td>{row.sku}</Table.Td>
              {row.weekly_history.map((week) => (
                <Table.Td key={week.label}>
                  {row.has_history ? `${week.quantity}個` : shortageLabels.no_history}
                </Table.Td>
              ))}
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </ReportPageView>
  )
}
