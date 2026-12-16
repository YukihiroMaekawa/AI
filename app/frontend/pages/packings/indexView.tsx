import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { Alert, Badge, Button, Card, Checkbox, Group, Stack, Table, Text } from '@mantine/core'
import { CheckCheck, Package, Undo2 } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import type { Pagination, StatusInfo, ScreenPermissions } from '../../types'

type PackingBox = {
  id: number
  slip_number: string
  delivery_type_label: string
  status_label: string
  shipped: boolean
  returned: boolean
  items_count: number
  total_quantity: number
  order_numbers: string[]
  consolidated: boolean
}

export type PackingOrderRow = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  // 操作可否はサーバー側の判定結果（フロントは表示に徹する）
  packable: boolean
  unpackable: boolean
  boxed: boolean
  slip_number: string | null
  boxes: PackingBox[]
} & StatusInfo

export type PackingResult = {
  packed: string[]
  failed: { order_number: string; reason: string }[]
}

function ResultAlert({ result }: { result: PackingResult }) {
  if (result.packed.length > 0) {
    return (
      <Alert color="teal" mb="md">
        箱割りしました: {result.packed.join('、')}
      </Alert>
    )
  }
  if (result.failed.length > 0) {
    return (
      <Alert color="red" mb="md">
        {result.failed.map((f) => `${f.order_number}: ${f.reason}`).join(' / ')}
      </Alert>
    )
  }
  return null
}

function boxBadgeColor(box: PackingBox) {
  if (box.returned) return 'red'
  if (box.shipped) return 'gray'
  return 'blue'
}

function BoxChips({ order }: { order: PackingOrderRow }) {
  return (
    <Stack gap={4}>
      {order.boxes.map((box) => (
        <Group key={box.id} gap="xs" wrap="nowrap">
          <Badge variant="light" color={boxBadgeColor(box)}>
            {box.delivery_type_label}
          </Badge>
          <Button
            component={Link}
            href={`/shipment_boxes/${box.id}/delivery_slip`}
            size="compact-xs"
            variant="subtle"
          >
            {box.slip_number}
          </Button>
          <Text size="xs" c="dimmed">
            {box.items_count}明細 / {box.total_quantity}個 / {box.status_label}
          </Text>
          {box.consolidated && (
            <Badge variant="light" color="grape">
              同梱: {box.order_numbers.join('、')}
            </Badge>
          )}
        </Group>
      ))}
    </Stack>
  )
}

function RowAction({
  permissions,
  order,
  onPackOne,
  onUnpack,
}: {
  permissions: ScreenPermissions
  order: PackingOrderRow
  onPackOne: (id: number) => void
  onUnpack: (order: PackingOrderRow) => void
}) {
  if (!permissions.update) return null
  if (order.packable) {
    return (
      <Button size="xs" leftSection={<Package size={14} />} onClick={() => onPackOne(order.id)}>
        箱割りする
      </Button>
    )
  }
  if (order.unpackable) {
    return (
      <Button
        size="xs"
        variant="subtle"
        color="red"
        leftSection={<Undo2 size={14} />}
        onClick={() => onUnpack(order)}
      >
        箱割り取消
      </Button>
    )
  }
  return null
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function PackingListView({
  permissions,
  orders,
  result,
  selectedIds,
  allSelected,
  isSelectable,
  onToggle,
  onToggleAll,
  onPackOne,
  onBulkPack,
  onUnpack,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  orders: PackingOrderRow[]
  result: PackingResult | null
  selectedIds: number[]
  allSelected: boolean
  isSelectable: (order: PackingOrderRow) => boolean
  onToggle: (id: number) => void
  onToggleAll: () => void
  onPackOne: (id: number) => void
  onBulkPack: () => void
  onUnpack: (order: PackingOrderRow) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="xs">箱割り</PageTitle>
      <Text c="dimmed" size="sm" mb="lg">
        引当済みの注文を配送種別（通常／メール便／クール便）と容積率で箱に分けます。箱が1枚の伝票になり、検品・出庫は箱単位で行います
      </Text>

      {result && <ResultAlert result={result} />}

      <Card withBorder radius="lg" padding="lg">
        <Group justify="space-between" mb="sm">
          <Text fw={600}>箱割り対象の注文（{orders.length}件）</Text>
          {permissions.update && (
            <Button
              size="xs"
              leftSection={<CheckCheck size={15} />}
              disabled={selectedIds.length === 0}
              onClick={onBulkPack}
            >
              選択した{selectedIds.length}件を一括箱割り
            </Button>
          )}
        </Group>
        {orders.length === 0 ? (
          <Text c="dimmed" size="sm">
            対象の注文はありません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th w={36}>
                  <Checkbox
                    aria-label="引当済みの注文をすべて選択"
                    checked={allSelected}
                    onChange={onToggleAll}
                  />
                </Table.Th>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>販売用商品CD</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>出荷先</Table.Th>
                <Table.Th>配送予定日</Table.Th>
                <Table.Th>ステータス</Table.Th>
                <Table.Th>箱（伝票）</Table.Th>
                <Table.Th />
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {orders.map((order) => (
                <Table.Tr key={order.id}>
                  <Table.Td>
                    {isSelectable(order) && (
                      <Checkbox
                        aria-label={`${order.order_number} を選択`}
                        checked={selectedIds.includes(order.id)}
                        onChange={() => onToggle(order.id)}
                      />
                    )}
                  </Table.Td>
                  <Table.Td>{order.order_number}</Table.Td>
                  <Table.Td>{order.product_label}</Table.Td>
                  <Table.Td>{order.quantity}</Table.Td>
                  <Table.Td>{order.recipient_name}</Table.Td>
                  <Table.Td>{order.delivery_date}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={order.status} label={order.status_label} />
                  </Table.Td>
                  <Table.Td>{order.boxed ? <BoxChips order={order} /> : '−'}</Table.Td>
                  <Table.Td>
                    <RowAction
                      permissions={permissions}
                      order={order}
                      onPackOne={onPackOne}
                      onUnpack={onUnpack}
                    />
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        )}
      </Card>
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
