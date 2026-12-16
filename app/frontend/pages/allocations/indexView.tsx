import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import {
  Alert,
  Badge,
  Button,
  Card,
  Checkbox,
  Group,
  NativeSelect,
  Stack,
  Table,
  Text,
} from '@mantine/core'
import { ArrowRight, CheckCheck, CircleCheck, TriangleAlert } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, Pagination, StatusInfo, ScreenPermissions } from '../../types'

type AllocationLine = {
  product_label: string
  location_label: string
  shelf_label: string
  quantity: number
}

export type AllocationOrderRow = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  // 引当できる状態かはサーバー側の判定結果（allocatable は在庫が足りるか）
  awaiting_allocation: boolean
  warehouse_label: string | null
  total_available: number | null
  sufficient: boolean
  allocatable: boolean
  lines: AllocationLine[]
} & StatusInfo

export type AllocationResult = {
  allocated: string[]
  failed: { order_number: string; reason: string }[]
  notice?: string | null
}

function ResultAlert({ result }: { result: AllocationResult }) {
  const hasFailed = result.failed.length > 0
  return (
    <Alert
      color={hasFailed ? 'yellow' : 'teal'}
      icon={hasFailed ? <TriangleAlert size={16} /> : <CircleCheck size={16} />}
      title={hasFailed ? '処理結果' : '完了しました'}
      mb="lg"
    >
      <Stack gap={2}>
        {result.notice && <Text size="sm">{result.notice}</Text>}
        {result.allocated.length > 0 && (
          <Text size="sm">引当しました: {result.allocated.join(', ')}</Text>
        )}
        {result.failed.map((f) => (
          <Text size="sm" key={f.order_number}>
            {f.order_number}: {f.reason}
          </Text>
        ))}
      </Stack>
    </Alert>
  )
}

function AllocationInfo({ order }: { order: AllocationOrderRow }) {
  // 一覧の対象は未出荷と引当済みのみ。引当済みは内訳、未出荷は充足可否を出す
  if (!order.awaiting_allocation) {
    return (
      <Stack gap={2}>
        {order.warehouse_label && (
          <Text size="sm" fw={600}>
            {order.warehouse_label}
          </Text>
        )}
        {order.lines.map((line, i) => (
          <Text size="sm" key={i}>
            {line.product_label} — {line.location_label} / {line.shelf_label} ×{line.quantity}
          </Text>
        ))}
      </Stack>
    )
  }
  return (
    <Group gap="xs">
      <Text size="sm">引当可能 {order.total_available}</Text>
      <Badge color={order.sufficient ? 'teal' : 'red'} variant="light">
        {order.sufficient ? '足りる' : '不足'}
      </Badge>
    </Group>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function AllocationListView({
  permissions,
  orders,
  result,
  warehouses,
  warehouseId,
  selectedIds,
  allSelected,
  isSelectable,
  onToggle,
  onToggleAll,
  onAllocateOne,
  onBulkAllocate,
  onRelease,
  onWarehouseChange,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  orders: AllocationOrderRow[]
  result: AllocationResult | null
  warehouses: LabeledOption[]
  warehouseId: number | null
  selectedIds: number[]
  allSelected: boolean
  isSelectable: (order: AllocationOrderRow) => boolean
  onToggle: (id: number) => void
  onToggleAll: () => void
  onAllocateOne: (id: number) => void
  onBulkAllocate: () => void
  onRelease: (order: AllocationOrderRow) => void
  onWarehouseChange: (id: string) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="xs">在庫引当</PageTitle>
      <Text c="dimmed" size="sm" mb="md">
        未出荷の注文はこの画面から個別・一括で引当できます。引当は指定した倉庫の中だけで行います（倉庫を跨いだ引当はできません）
      </Text>
      <Group mb="lg" align="flex-end">
        <NativeSelect
          label="引当倉庫"
          value={warehouseId ?? ''}
          onChange={(e) => onWarehouseChange(e.target.value)}
          data={selectOptions(warehouses)}
          w={280}
        />
      </Group>

      {result && <ResultAlert result={result} />}

      <Card withBorder radius="lg" padding="lg">
        <Group justify="space-between" mb="sm">
          <Text fw={600}>引当対象の注文（{orders.length}件）</Text>
          {permissions.update && (
            <Button
              size="xs"
              leftSection={<CheckCheck size={15} />}
              disabled={selectedIds.length === 0}
              onClick={onBulkAllocate}
            >
              選択した{selectedIds.length}件を一括引当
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
                    aria-label="引当可能な注文をすべて選択"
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
                <Table.Th>引当情報</Table.Th>
                <Table.Th />
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {orders.map((order) => (
                <Table.Tr key={order.id}>
                  <Table.Td>
                    {order.awaiting_allocation && (
                      <Checkbox
                        aria-label={`${order.order_number} を選択`}
                        checked={selectedIds.includes(order.id)}
                        disabled={!isSelectable(order)}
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
                  <Table.Td>
                    <AllocationInfo order={order} />
                  </Table.Td>
                  <Table.Td>
                    {order.awaiting_allocation ? (
                      <Group gap="xs" wrap="nowrap">
                        {permissions.update && (
                          <Button
                            size="xs"
                            disabled={!order.allocatable}
                            onClick={() => onAllocateOne(order.id)}
                          >
                            引当する
                          </Button>
                        )}
                        <Button
                          component={Link}
                          href={`/orders/${order.id}/allocation`}
                          size="xs"
                          variant="subtle"
                          rightSection={<ArrowRight size={14} />}
                        >
                          プレビュー
                        </Button>
                      </Group>
                    ) : (
                      <Group gap="xs" wrap="nowrap">
                        <Button
                          component={Link}
                          href={`/orders/${order.id}/allocation`}
                          size="xs"
                          variant="light"
                          rightSection={<ArrowRight size={14} />}
                        >
                          内訳を見る
                        </Button>
                        {permissions.update && (
                          <Button
                            size="xs"
                            variant="subtle"
                            color="red"
                            onClick={() => onRelease(order)}
                          >
                            引当取消
                          </Button>
                        )}
                      </Group>
                    )}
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
