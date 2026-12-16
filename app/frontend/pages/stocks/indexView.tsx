import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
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
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, Pagination, ScreenPermissions } from '../../types'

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
  product_variant: {
    id: number
    sku: string
    sales_code: string
    product_code: string
    product_name: string
    color: string | null
    size: string | null
    label: string
  }
  total_quantity: number
  total_allocated: number
  total_available: number
  // 在庫アラート（SKU単位・全倉庫合計で判定済みの結果。対象外は null）
  low_stock_alert: { unallocated_quantity: number; low_stock_threshold: number } | null
  stocks: StockRow[]
}
export type StockFilters = { code: string; name: string; location_id: string; warehouse_id: string }

// 検索パネルの入力欄（SKU・販売用商品CD・商品コード・商品名・倉庫・ロケーション）
function StockSearchFields({
  locations,
  warehouses,
  form,
  onFormChange,
  onSearch,
}: {
  locations: LabeledOption[]
  warehouses: LabeledOption[]
  form: StockFilters
  onFormChange: (form: StockFilters) => void
  onSearch: () => void
}) {
  return (
    <SearchPanel onSearch={onSearch}>
      <TextInput
        label="SKU・販売用商品CD・商品コード"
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
        data={selectOptions(warehouses, 'すべて')}
      />
      <NativeSelect
        label="ロケーション"
        value={form.location_id}
        onChange={(e) => onFormChange({ ...form, location_id: e.target.value })}
        data={selectOptions(locations, 'すべて')}
      />
    </SearchPanel>
  )
}

// グループ見出しの合計表示（総在庫・引当済み・引当可能）
function GroupTotal({ label, value }: { label: string; value: number }) {
  return (
    <Text size="sm">
      {label}{' '}
      <Text span size="md" fw={700}>
        {value}
      </Text>
    </Text>
  )
}

// 倉庫×SKUのグループカード（合計と棚・ロット別の在庫行）
function StockGroupCard({
  permissions,
  group,
  onDelete,
}: {
  permissions: ScreenPermissions
  group: StockGroup
  onDelete: (row: StockRow) => void
}) {
  return (
    <Paper withBorder radius="md" p="md">
      <Group justify="space-between" mb="sm">
        <Title order={4}>
          {group.product_variant.product_name}
          {[group.product_variant.color, group.product_variant.size].filter(Boolean).length > 0 &&
            `（${[group.product_variant.color, group.product_variant.size].filter(Boolean).join(' / ')}）`}
          <Text span size="sm" c="dimmed" ml="sm">
            SKU {group.product_variant.sku} / 販売用商品CD {group.product_variant.sales_code}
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
          <GroupTotal label="総在庫" value={group.total_quantity} />
          <GroupTotal label="引当済み" value={group.total_allocated} />
          <GroupTotal label="引当可能" value={group.total_available} />
        </Group>
      </Group>
      <ScrollableTable>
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
                  {permissions.create && (
                    <Button
                      component={Link}
                      href={`/stocks/${row.id}/disposal/new`}
                      size="xs"
                      variant="subtle"
                      color="red"
                    >
                      廃棄
                    </Button>
                  )}
                  {permissions.update && (
                    <Button
                      component={Link}
                      href={`/stocks/${row.id}/edit`}
                      size="xs"
                      variant="subtle"
                    >
                      数量編集
                    </Button>
                  )}
                  {permissions.destroy && (
                    <Button size="xs" variant="subtle" color="red" onClick={() => onDelete(row)}>
                      削除
                    </Button>
                  )}
                </Group>
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </Paper>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function StocksIndexView({
  permissions,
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
  permissions: ScreenPermissions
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
        <PageTitle>在庫管理</PageTitle>
        <Group gap="sm">
          <Button
            component="a"
            href={exportHref}
            variant="default"
            leftSection={<Download size={16} />}
          >
            CSVダウンロード
          </Button>
          {permissions.create && (
            <Button component={Link} href="/stocks/new" leftSection={<Plus size={16} />}>
              在庫登録
            </Button>
          )}
        </Group>
      </Group>

      <StockSearchFields
        locations={locations}
        warehouses={warehouses}
        form={form}
        onFormChange={onFormChange}
        onSearch={onSearch}
      />

      {groups.length === 0 ? (
        <Text c="dimmed">在庫が登録されていません</Text>
      ) : (
        <Stack gap="lg">
          {groups.map((group) => (
            <StockGroupCard
              key={`${group.warehouse.id}-${group.product_variant.id}`}
              permissions={permissions}
              group={group}
              onDelete={onDelete}
            />
          ))}
        </Stack>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
