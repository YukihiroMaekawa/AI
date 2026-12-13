import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, Stack, Table, Text } from '@mantine/core'
import { Download } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import { errText, formatNumber } from '../../lib/format'
import type { StatusInfo } from '../../types'

export type PurchaseOrderDetailLine = {
  id: number
  product_id: number
  product_label: string
  quantity: number
  unit_price: number
  tax_rate: number
  amount: number
}

export type PurchaseOrderDetail = {
  id: number
  order_number: string
  supplier_label: string
  warehouse_label: string
  order_date: string
  desired_delivery_date: string
  subtotal: number
  tax_total: number
  total_amount: number
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  editable: boolean
  deletable: boolean
  placeable: boolean
  completable: boolean
  cancellable: boolean
  lines: PurchaseOrderDetailLine[]
} & StatusInfo

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない。
// 金額・税額と操作可否はサーバー側の判定結果を表示するだけ
export default function PurchaseOrderShowView({
  purchaseOrder,
  errors,
  onPlaceOrder,
  onComplete,
  onCancel,
  onDelete,
}: {
  purchaseOrder: PurchaseOrderDetail
  errors: Partial<Record<string, string | string[]>>
  onPlaceOrder: () => void
  onComplete: () => void
  onCancel: () => void
  onDelete: () => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Group gap="sm">
          <PageTitle>発注詳細（{purchaseOrder.order_number}）</PageTitle>
          <StatusBadge status={purchaseOrder.status} label={purchaseOrder.status_label} />
        </Group>
        <Group gap="sm">
          <Button
            component="a"
            href={`/purchase_orders/${purchaseOrder.id}/pdf`}
            variant="default"
            leftSection={<Download size={16} />}
          >
            発注書PDF
          </Button>
          {purchaseOrder.editable && (
            <Button component={Link} href={`/purchase_orders/${purchaseOrder.id}/edit`}>
              編集
            </Button>
          )}
        </Group>
      </Group>

      {errText(errors.base) && (
        <Text size="sm" c="red" mb="md">
          {errText(errors.base)}
        </Text>
      )}

      <Paper withBorder radius="md" p="lg" mb="lg">
        <Stack gap="xs">
          <Text>発注先: {purchaseOrder.supplier_label}</Text>
          <Text>納品先倉庫: {purchaseOrder.warehouse_label}</Text>
          <Text>発注日: {purchaseOrder.order_date}</Text>
          <Text>納品希望日: {purchaseOrder.desired_delivery_date}</Text>
        </Stack>
      </Paper>

      <Paper withBorder radius="md" style={{ overflow: 'hidden' }} mb="lg">
        <ScrollableTable striped verticalSpacing="sm">
          <Table.Thead>
            <Table.Tr>
              <Table.Th>商品</Table.Th>
              <Table.Th>個数</Table.Th>
              <Table.Th>単価（税抜）</Table.Th>
              <Table.Th>税率</Table.Th>
              <Table.Th>金額（税抜）</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {purchaseOrder.lines.map((line) => (
              <Table.Tr key={line.id}>
                <Table.Td>{line.product_label}</Table.Td>
                <Table.Td>{line.quantity}</Table.Td>
                <Table.Td>{formatNumber(line.unit_price)}円</Table.Td>
                <Table.Td>{line.tax_rate}%</Table.Td>
                <Table.Td>{formatNumber(line.amount)}円</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      </Paper>

      <Paper withBorder radius="md" p="lg" mb="lg" maw={480}>
        <Stack gap="xs">
          <Group justify="space-between">
            <Text>税抜小計</Text>
            <Text>{formatNumber(purchaseOrder.subtotal)}円</Text>
          </Group>
          {purchaseOrder.tax_breakdown.map((row) => (
            <Group key={row.tax_rate} justify="space-between">
              <Text>
                消費税（{row.tax_rate}%対象 {formatNumber(row.taxable_amount)}円）
              </Text>
              <Text>{formatNumber(row.tax_amount)}円</Text>
            </Group>
          ))}
          <Group justify="space-between">
            <Text fw={700}>合計金額（税込）</Text>
            <Text fw={700}>{formatNumber(purchaseOrder.total_amount)}円</Text>
          </Group>
        </Stack>
      </Paper>

      <Group gap="sm">
        {purchaseOrder.placeable && <Button onClick={onPlaceOrder}>発注する</Button>}
        {purchaseOrder.completable && <Button onClick={onComplete}>完了にする</Button>}
        {purchaseOrder.cancellable && (
          <Button variant="default" color="red" onClick={onCancel}>
            キャンセルする
          </Button>
        )}
        {purchaseOrder.deletable && (
          <Button variant="subtle" color="red" onClick={onDelete}>
            削除
          </Button>
        )}
        <Button component={Link} href="/purchase_orders" variant="subtle" color="gray">
          一覧に戻る
        </Button>
      </Group>
    </div>
  )
}
