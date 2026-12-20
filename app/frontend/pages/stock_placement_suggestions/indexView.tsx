import { Button, Card, NativeSelect, Stack, Table, Text } from '@mantine/core'
import Pager from '../../components/Pager'
import PageTitle from '../../components/PageTitle'
import type { Pagination } from '../../types'

export type StockPlacementSuggestionRow = {
  source_stock_id: number
  destination_shelf_id: number
  sku: string
  product_name: string
  net_shipped_quantity: number
  source_shelf_label: string
  destination_shelf_label: string
  quantity: number
}

export default function StockPlacementSuggestionsIndexView({
  periodDays,
  periodOptions,
  rows,
  pagination,
  canUpdate,
  processingId,
  onChangePeriod,
  onPageChange,
  onApply,
}: {
  periodDays: number
  periodOptions: number[]
  rows: StockPlacementSuggestionRow[]
  pagination: Pagination
  canUpdate: boolean
  processingId: number | null
  onChangePeriod: (value: string) => void
  onPageChange: (page: number) => void
  onApply: (row: StockPlacementSuggestionRow) => void
}) {
  return (
    <Stack>
      <PageTitle>在庫配置提案</PageTitle>
      <Text c="dimmed" size="sm">
        出荷実績の多いSKUを、同じ倉庫内の出荷口に近い棚へ移す提案です。移動可能数を確認し、棚移動を確定してください。
      </Text>
      <NativeSelect
        label="出荷実績の期間"
        value={periodDays}
        onChange={(event) => onChangePeriod(event.currentTarget.value)}
        data={periodOptions.map((days) => ({
          value: String(days),
          label: `${days}日`,
        }))}
      />
      {rows.length === 0 ? (
        <Card withBorder radius="lg" padding="lg">
          <Text c="dimmed">現在、移動可能な配置提案はありません</Text>
        </Card>
      ) : (
        <Table.ScrollContainer minWidth={900}>
          <Table highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>SKU</Table.Th>
                <Table.Th>商品名</Table.Th>
                <Table.Th>期間内出荷数（返品差引後）</Table.Th>
                <Table.Th>移動元</Table.Th>
                <Table.Th>移動先</Table.Th>
                <Table.Th>数量</Table.Th>
                {canUpdate && <Table.Th>確認</Table.Th>}
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rows.map((row) => (
                <Table.Tr key={row.source_stock_id}>
                  <Table.Td>{row.sku}</Table.Td>
                  <Table.Td>{row.product_name}</Table.Td>
                  <Table.Td>{row.net_shipped_quantity}個</Table.Td>
                  <Table.Td>{row.source_shelf_label}</Table.Td>
                  <Table.Td>{row.destination_shelf_label}</Table.Td>
                  <Table.Td>{row.quantity}個</Table.Td>
                  {canUpdate && (
                    <Table.Td>
                      <Button
                        size="xs"
                        loading={processingId === row.source_stock_id}
                        disabled={processingId !== null}
                        onClick={() => onApply(row)}
                      >
                        棚移動を確定
                      </Button>
                    </Table.Td>
                  )}
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Table.ScrollContainer>
      )}
      {rows.length > 0 && <Pager pagination={pagination} onPageChange={onPageChange} />}
    </Stack>
  )
}
