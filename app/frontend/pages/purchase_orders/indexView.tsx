import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Table, Text, TextInput, Title } from '@mantine/core'
import { Plus } from 'lucide-react'
import { StatusBadge } from '../../components/ui'
import Pager, { Pagination } from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { formatNumber } from '../../lib/format'
import type { LabeledOption } from '../../types'

export type PurchaseOrder = {
  id: number
  order_number: string
  product_label: string
  lines: { product_label: string; quantity: number }[]
  quantity: number
  supplier_label: string
  supplier_name: string
  warehouse_label: string
  order_date: string
  desired_delivery_date: string
  status: string
  status_label: string
  subtotal: number
  tax_total: number
  total_amount: number
  editable: boolean
  deletable: boolean
}

export type PurchaseOrderFilters = {
  order_number: string
  supplier_id: string
  warehouse_id: string
  status: string
  ordered_from: string
  ordered_to: string
}

export type { Pagination }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function PurchaseOrdersIndexView({
  purchaseOrders,
  pagination,
  suppliers,
  warehouses,
  statuses,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  purchaseOrders: PurchaseOrder[]
  pagination: Pagination
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  statuses: { value: string; label: string }[]
  form: PurchaseOrderFilters
  onFormChange: (form: PurchaseOrderFilters) => void
  onSearch: () => void
  onDelete: (purchaseOrder: PurchaseOrder) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Title order={2}>発注一覧</Title>
        <Button component={Link} href="/purchase_orders/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="発注番号"
          value={form.order_number}
          onChange={(e) => onFormChange({ ...form, order_number: e.target.value })}
        />
        <NativeSelect
          label="仕入先"
          value={form.supplier_id}
          onChange={(e) => onFormChange({ ...form, supplier_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...suppliers.map((s) => ({ value: String(s.id), label: s.label })),
          ]}
        />
        <NativeSelect
          label="納品先倉庫"
          value={form.warehouse_id}
          onChange={(e) => onFormChange({ ...form, warehouse_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...warehouses.map((w) => ({ value: String(w.id), label: w.label })),
          ]}
        />
        <NativeSelect
          label="ステータス"
          value={form.status}
          onChange={(e) => onFormChange({ ...form, status: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...statuses]}
        />
        <TextInput
          label="発注日（から）"
          type="date"
          value={form.ordered_from}
          onChange={(e) => onFormChange({ ...form, ordered_from: e.target.value })}
        />
        <TextInput
          label="発注日（まで）"
          type="date"
          value={form.ordered_to}
          onChange={(e) => onFormChange({ ...form, ordered_to: e.target.value })}
        />
      </SearchPanel>

      {purchaseOrders.length === 0 ? (
        <Text c="dimmed">該当する発注がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>発注番号</Table.Th>
                <Table.Th>仕入先</Table.Th>
                <Table.Th>納品先倉庫</Table.Th>
                <Table.Th>商品</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>合計金額（税込）</Table.Th>
                <Table.Th>発注日</Table.Th>
                <Table.Th>納品希望日</Table.Th>
                <Table.Th>ステータス</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {purchaseOrders.map((purchaseOrder) => (
                <Table.Tr key={purchaseOrder.id}>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/purchase_orders/${purchaseOrder.id}`}
                      size="xs"
                      variant="subtle"
                      px={0}
                    >
                      {purchaseOrder.order_number}
                    </Button>
                  </Table.Td>
                  <Table.Td>{purchaseOrder.supplier_name}</Table.Td>
                  <Table.Td>{purchaseOrder.warehouse_label}</Table.Td>
                  <Table.Td>
                    {purchaseOrder.lines.map((line, i) => (
                      <Text key={i} size="sm">
                        {line.product_label}
                      </Text>
                    ))}
                  </Table.Td>
                  <Table.Td>
                    {purchaseOrder.lines.map((line, i) => (
                      <Text key={i} size="sm">
                        {line.quantity}
                      </Text>
                    ))}
                  </Table.Td>
                  <Table.Td>{formatNumber(purchaseOrder.total_amount)}円</Table.Td>
                  <Table.Td>{purchaseOrder.order_date}</Table.Td>
                  <Table.Td>{purchaseOrder.desired_delivery_date}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={purchaseOrder.status} label={purchaseOrder.status_label} />
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {/* 編集・削除はサーバー側が判定した editable / deletable のものだけ表示する */}
                      {purchaseOrder.editable && (
                        <Button
                          component={Link}
                          href={`/purchase_orders/${purchaseOrder.id}/edit`}
                          size="xs"
                          variant="subtle"
                        >
                          編集
                        </Button>
                      )}
                      {purchaseOrder.deletable && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onDelete(purchaseOrder)}
                        >
                          削除
                        </Button>
                      )}
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
