import { Link } from '@inertiajs/react'
import {
  Badge,
  Button,
  Group,
  NativeSelect,
  Paper,
  Stack,
  Table,
  Text,
  TextInput,
  Title,
} from '@mantine/core'
import { Download, Plus, TriangleAlert } from 'lucide-react'
import Pager, { Pagination } from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { LabeledOption } from '../../types'

export type { Pagination }

export type StockRow = {
  id: number
  location_label: string
  shelf_code: string
  shelf_name: string
  lot_number: string
  expiry_date: string | null
  quantity: number
  allocated_quantity: number
  available_quantity: number
  expired_quantity: number
}
export type StockGroup = {
  warehouse: { id: number; code: string; name: string }
  product: { id: number; code: string; name: string }
  total_quantity: number
  total_allocated: number
  total_available: number
  // 在庫アラート（商品単位・全倉庫合計で判定済みの結果。対象外は null）
  low_stock_alert: { unallocated_quantity: number; low_stock_threshold: number } | null
  stocks: StockRow[]
}
export type StockFilters = { code: string; name: string; location_id: string; warehouse_id: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function StocksIndexView({
  groups,
  pagination,
  locations,
  warehouses,
  form,
  exportHref,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  groups: StockGroup[]
  pagination: Pagination
  locations: LabeledOption[]
  warehouses: LabeledOption[]
  form: StockFilters
  exportHref: string
  onFormChange: (form: StockFilters) => void
  onSearch: () => void
  onDelete: (row: StockRow) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Title order={2}>在庫管理</Title>
        <Group gap="sm">
          <Button
            component="a"
            href={exportHref}
            variant="default"
            leftSection={<Download size={16} />}
          >
            CSVダウンロード
          </Button>
          <Button component={Link} href="/stocks/new" leftSection={<Plus size={16} />}>
            在庫登録
          </Button>
        </Group>
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="商品コード"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="商品名"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
        <NativeSelect
          label="倉庫"
          value={form.warehouse_id}
          onChange={(e) => onFormChange({ ...form, warehouse_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...warehouses.map((wh) => ({ value: String(wh.id), label: wh.label })),
          ]}
        />
        <NativeSelect
          label="ロケーション"
          value={form.location_id}
          onChange={(e) => onFormChange({ ...form, location_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...locations.map((loc) => ({ value: String(loc.id), label: loc.label })),
          ]}
        />
      </SearchPanel>

      {groups.length === 0 ? (
        <Text c="dimmed">在庫が登録されていません</Text>
      ) : (
        <Stack gap="lg">
          {groups.map((group) => (
            <Paper key={`${group.warehouse.id}-${group.product.id}`} withBorder radius="md" p="md">
              <Group justify="space-between" mb="sm">
                <Title order={4}>
                  {group.product.name}
                  <Text span size="sm" c="dimmed" ml="sm">
                    {group.product.code}
                  </Text>
                  <Text span size="sm" c="blue" ml="sm">
                    {group.warehouse.code} {group.warehouse.name}
                  </Text>
                  {group.low_stock_alert && (
                    <Badge
                      variant="light"
                      color="red"
                      radius="sm"
                      ml="sm"
                      leftSection={<TriangleAlert size={12} />}
                    >
                      在庫アラート（未引当 {group.low_stock_alert.unallocated_quantity} / 下限{' '}
                      {group.low_stock_alert.low_stock_threshold}）
                    </Badge>
                  )}
                </Title>
                <Group gap="lg">
                  <Text size="sm">
                    総在庫{' '}
                    <Text span size="md" fw={700}>
                      {group.total_quantity}
                    </Text>
                  </Text>
                  <Text size="sm">
                    引当済み{' '}
                    <Text span size="md" fw={700}>
                      {group.total_allocated}
                    </Text>
                  </Text>
                  <Text size="sm">
                    引当可能{' '}
                    <Text span size="md" fw={700}>
                      {group.total_available}
                    </Text>
                  </Text>
                </Group>
              </Group>
              <Table>
                <Table.Tbody>
                  {group.stocks.map((row) => (
                    <Table.Tr key={row.id}>
                      <Table.Td>{row.location_label}</Table.Td>
                      <Table.Td>
                        棚{row.shelf_code}
                        {row.shelf_name ? `（${row.shelf_name}）` : ''}
                      </Table.Td>
                      <Table.Td>
                        <Text span size="sm" c="dimmed">
                          ロット {row.lot_number}
                        </Text>
                        <Text span size="sm" c="dimmed" ml="sm">
                          賞味期限 {row.expiry_date ?? 'なし'}
                        </Text>
                      </Table.Td>
                      <Table.Td>
                        {row.quantity} 個
                        <Text span size="sm" c="dimmed" ml="sm">
                          （引当済 {row.allocated_quantity} / 引当可能 {row.available_quantity}
                          {row.expired_quantity > 0 ? ` / 期限切れ ${row.expired_quantity}` : ''}）
                        </Text>
                      </Table.Td>
                      <Table.Td style={{ textAlign: 'right' }}>
                        <Group gap="xs" justify="flex-end">
                          <Button
                            component={Link}
                            href={`/stock_transfers/new?stock_id=${row.id}`}
                            size="xs"
                            variant="subtle"
                          >
                            移動
                          </Button>
                          <Button
                            component={Link}
                            href={`/stocks/${row.id}/disposal/new`}
                            size="xs"
                            variant="subtle"
                            color="red"
                          >
                            廃棄
                          </Button>
                          <Button
                            component={Link}
                            href={`/stocks/${row.id}/edit`}
                            size="xs"
                            variant="subtle"
                          >
                            数量編集
                          </Button>
                          <Button
                            size="xs"
                            variant="subtle"
                            color="red"
                            onClick={() => onDelete(row)}
                          >
                            削除
                          </Button>
                        </Group>
                      </Table.Td>
                    </Table.Tr>
                  ))}
                </Table.Tbody>
              </Table>
            </Paper>
          ))}
        </Stack>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
