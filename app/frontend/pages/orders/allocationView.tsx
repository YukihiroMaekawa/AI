import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Alert, Button, Group, NativeSelect, Paper, Stack, Table, Text } from '@mantine/core'
import { AlertCircle } from 'lucide-react'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type AllocationOrderInfo = {
  id: number
  order_number: string
  warehouse_label: string | null
  lines: { product_label: string; quantity: number }[]
  quantity: number
  recipient_name: string
  delivery_date: string
  status: string
  status_label: string
}

export type AllocationRow = {
  product_label?: string
  location_label: string
  shelf_label: string
  stock_quantity: number
  allocated_quantity: number
  available_quantity: number
  take: number
}

export type LinePlan = {
  product_label: string
  quantity: number
  rows: AllocationRow[]
  total_available: number
  sufficient: boolean
}

function StockTable({ rows, lastHeader }: { rows: AllocationRow[]; lastHeader: string }) {
  return (
    <ScrollableTable striped highlightOnHover>
      <Table.Thead>
        <Table.Tr>
          <Table.Th>ロケーション</Table.Th>
          <Table.Th>棚</Table.Th>
          <Table.Th>在庫数</Table.Th>
          <Table.Th>引当済み数</Table.Th>
          <Table.Th>引当可能数</Table.Th>
          <Table.Th>{lastHeader}</Table.Th>
        </Table.Tr>
      </Table.Thead>
      <Table.Tbody>
        {rows.map((row, i) => (
          <Table.Tr key={i}>
            <Table.Td>{row.location_label}</Table.Td>
            <Table.Td>{row.shelf_label}</Table.Td>
            <Table.Td>{row.stock_quantity}</Table.Td>
            <Table.Td>{row.allocated_quantity}</Table.Td>
            <Table.Td>{row.available_quantity}</Table.Td>
            <Table.Td fw={600}>{row.take}</Table.Td>
          </Table.Tr>
        ))}
      </Table.Tbody>
    </ScrollableTable>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function AllocationView({
  order,
  mode,
  rows,
  linePlans,
  sufficient,
  warehouses,
  warehouseId,
  onWarehouseChange,
  onAllocate,
  onRelease,
}: {
  order: AllocationOrderInfo
  mode: 'preview' | 'allocated'
  rows?: AllocationRow[]
  linePlans?: LinePlan[]
  sufficient?: boolean
  warehouses?: LabeledOption[]
  warehouseId?: number | null
  onWarehouseChange?: (id: string) => void
  onAllocate: () => void
  onRelease: () => void
}) {
  return (
    <div>
      <PageTitle mb="lg">在庫引当</PageTitle>

      <Paper withBorder radius="md" p="md" mb="lg">
        <Text mb={4}>
          注文番号:{' '}
          <Text span fw={600}>
            {order.order_number}
          </Text>
          （{order.status_label}）
        </Text>
        <Stack gap={2} mb={4}>
          {order.lines.map((line, i) => (
            <Text key={i}>
              商品: {line.product_label} / 個数: {line.quantity}
            </Text>
          ))}
        </Stack>
        <Text>
          出荷先: {order.recipient_name} / 配送予定日: {order.delivery_date}
        </Text>
        {mode === 'preview' ? (
          <NativeSelect
            label="引当倉庫（この倉庫の中だけで引き当てます）"
            mt="sm"
            maw={360}
            value={warehouseId ?? ''}
            onChange={(e) => onWarehouseChange?.(e.target.value)}
            data={selectOptions(warehouses ?? [])}
          />
        ) : (
          order.warehouse_label && (
            <Text mt={4}>
              引当倉庫:{' '}
              <Text span fw={600}>
                {order.warehouse_label}
              </Text>
            </Text>
          )
        )}
      </Paper>

      {mode === 'preview' ? (
        <Stack gap="lg" mb="lg">
          {(linePlans ?? []).map((plan, i) => (
            <div key={i}>
              <Text fw={600} mb="xs">
                {plan.product_label}（必要数 {plan.quantity}）
              </Text>
              {!plan.sufficient && (
                <Alert color="red" icon={<AlertCircle size={16} />} mb="sm">
                  在庫が不足しています。必要数 {plan.quantity} に対して、引当可能数は{' '}
                  {plan.total_available} です。
                </Alert>
              )}
              <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
                <StockTable rows={plan.rows} lastHeader="今回の引当数" />
              </Paper>
            </div>
          ))}
        </Stack>
      ) : (
        <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>商品</Table.Th>
                <Table.Th>ロケーション</Table.Th>
                <Table.Th>棚</Table.Th>
                <Table.Th>在庫数</Table.Th>
                <Table.Th>引当済み数</Table.Th>
                <Table.Th>引当可能数</Table.Th>
                <Table.Th>引当数</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {(rows ?? []).map((row, i) => (
                <Table.Tr key={i}>
                  <Table.Td>{row.product_label}</Table.Td>
                  <Table.Td>{row.location_label}</Table.Td>
                  <Table.Td>{row.shelf_label}</Table.Td>
                  <Table.Td>{row.stock_quantity}</Table.Td>
                  <Table.Td>{row.allocated_quantity}</Table.Td>
                  <Table.Td>{row.available_quantity}</Table.Td>
                  <Table.Td fw={600}>{row.take}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Group>
        {mode === 'preview' ? (
          <Button onClick={onAllocate} disabled={!sufficient}>
            引当を確定する
          </Button>
        ) : (
          <Button onClick={onRelease} color="red">
            引当を取り消す
          </Button>
        )}
        <Button component={Link} href="/orders" variant="subtle" color="gray">
          注文一覧に戻る
        </Button>
      </Group>
    </div>
  )
}
