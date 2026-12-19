import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { ScrollableTable, StatusBadge } from '../../components/ui'
import type { LabeledOption, Pagination, ScreenPermissions, ValueOption } from '../../types'

export type Stocktaking = {
  id: number
  warehouse_label: string
  status: string
  status_label: string
  lines_count: number
  counted_count: number
  difference_count: number
  created_at: string
  completed_at: string | null
  cancelled_at: string | null
}

export type StocktakingFilters = {
  warehouse_id: string
  status: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
// （状態ラベル・件数はサーバー側が作り、ここは表示に徹する）
export default function StocktakingsIndexView({
  permissions,
  stocktakings,
  pagination,
  warehouses,
  statuses,
  form,
  startWarehouseId,
  onFormChange,
  onStartWarehouseChange,
  onStart,
  onSearch,
  onPageChange,
}: {
  permissions: ScreenPermissions
  stocktakings: Stocktaking[]
  pagination: Pagination
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  form: StocktakingFilters
  startWarehouseId: string
  onFormChange: (form: StocktakingFilters) => void
  onStartWarehouseChange: (warehouseId: string) => void
  onStart: () => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">棚卸し</PageTitle>

      {permissions.create && (
        <Paper withBorder radius="md" p="lg" mb="lg">
          <Text fw={700} mb="sm">
            棚卸しを開始する（倉庫単位）
          </Text>
          <Group align="flex-end">
            <NativeSelect
              label="倉庫"
              value={startWarehouseId}
              onChange={(e) => onStartWarehouseChange(e.target.value)}
              data={[
                { value: '', label: '選択してください' },
                ...warehouses.map((warehouse) => ({
                  value: String(warehouse.id),
                  label: warehouse.label,
                })),
              ]}
            />
            <Button onClick={onStart} disabled={startWarehouseId === ''}>
              棚卸しを開始
            </Button>
          </Group>
          <Text size="sm" c="dimmed" mt="sm">
            開始時点の対象倉庫の在庫が明細に並びます。実数を入力して差異を確認し、確定すると在庫へ反映されます。
          </Text>
        </Paper>
      )}

      <SearchPanel onSearch={onSearch}>
        <NativeSelect
          label="倉庫"
          value={form.warehouse_id}
          onChange={(e) => onFormChange({ ...form, warehouse_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...warehouses.map((warehouse) => ({
              value: String(warehouse.id),
              label: warehouse.label,
            })),
          ]}
        />
        <NativeSelect
          label="状態"
          value={form.status}
          onChange={(e) => onFormChange({ ...form, status: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...statuses]}
        />
      </SearchPanel>

      {stocktakings.length === 0 ? (
        <Text c="dimmed">棚卸しはまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>開始日時</Table.Th>
                <Table.Th>倉庫</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>明細</Table.Th>
                <Table.Th>実数入力</Table.Th>
                <Table.Th>差異あり</Table.Th>
                <Table.Th></Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {stocktakings.map((stocktaking) => (
                <Table.Tr key={stocktaking.id}>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>
                    {new Date(stocktaking.created_at).toLocaleString('ja-JP')}
                  </Table.Td>
                  <Table.Td>{stocktaking.warehouse_label}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={stocktaking.status} label={stocktaking.status_label} />
                  </Table.Td>
                  <Table.Td>{stocktaking.lines_count}件</Table.Td>
                  <Table.Td>
                    {stocktaking.counted_count} / {stocktaking.lines_count}件
                  </Table.Td>
                  <Table.Td>{stocktaking.difference_count}件</Table.Td>
                  <Table.Td>
                    <Button component={Link} href={`/stocktakings/${stocktaking.id}`} size="xs">
                      開く
                    </Button>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
