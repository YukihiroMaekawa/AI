import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { NativeSelect, Paper, Table, Text, TextInput } from '@mantine/core'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ValueOption } from '../../types'

export type StockMovement = {
  id: number
  created_at: string
  kind_label: string
  sku: string
  product_label: string
  shelf_label: string
  lot_number: string | null
  expiry_date: string | null
  quantity_delta: number
  quantity_delta_label: string
  quantity_after: number
  reference_label: string | null
}

export type StockMovementFilters = {
  code: string
  kind: string
  date_from: string
  date_to: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
// （種別ラベル・増減表示はサーバー側が作り、ここは表示に徹する）
export default function StockMovementsIndexView({
  movements,
  pagination,
  kindOptions,
  form,
  onFormChange,
  onSearch,
  onPageChange,
}: {
  movements: StockMovement[]
  pagination: Pagination
  kindOptions: ValueOption[]
  form: StockMovementFilters
  onFormChange: (form: StockMovementFilters) => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">在庫移動台帳</PageTitle>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="SKU・商品名"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <NativeSelect
          label="種別"
          value={form.kind}
          onChange={(e) => onFormChange({ ...form, kind: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...kindOptions]}
        />
        <TextInput
          label="日付（から）"
          type="date"
          value={form.date_from}
          onChange={(e) => onFormChange({ ...form, date_from: e.target.value })}
        />
        <TextInput
          label="日付（まで）"
          type="date"
          value={form.date_to}
          onChange={(e) => onFormChange({ ...form, date_to: e.target.value })}
        />
      </SearchPanel>

      {movements.length === 0 ? (
        <Text c="dimmed">在庫の移動はまだ記録されていません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>日時</Table.Th>
                <Table.Th>種別</Table.Th>
                <Table.Th>商品</Table.Th>
                <Table.Th>棚</Table.Th>
                <Table.Th>ロット</Table.Th>
                <Table.Th>増減</Table.Th>
                <Table.Th>変更後在庫数</Table.Th>
                <Table.Th>関連</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {movements.map((movement) => (
                <Table.Tr key={movement.id}>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>
                    {new Date(movement.created_at).toLocaleString('ja-JP')}
                  </Table.Td>
                  <Table.Td>{movement.kind_label}</Table.Td>
                  <Table.Td>{movement.product_label}</Table.Td>
                  <Table.Td>{movement.shelf_label}</Table.Td>
                  <Table.Td>
                    {movement.lot_number ?? '-'}
                    {movement.expiry_date && (
                      <Text size="xs" c="dimmed">
                        期限 {movement.expiry_date}
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>{movement.quantity_delta_label}</Table.Td>
                  <Table.Td>{movement.quantity_after}</Table.Td>
                  <Table.Td>{movement.reference_label ?? '-'}</Table.Td>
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
