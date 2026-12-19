import { Link } from '@inertiajs/react'
import { Button, Group, Paper, Stack, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { ScrollableTable, StatusBadge } from '../../components/ui'
import { errText, formatNumber } from '../../lib/format'
import type { PageErrors, ScreenPermissions } from '../../types'

export type SupplierPaymentNoticeLine = {
  id: number
  order_number: string
  order_date: string
  warehouse_label: string
  product_code: string
  product_label: string
  sales_code: string
  sku: string
  quantity: number
  unit_price: number
  tax_rate: number
  amount_excluding_tax: number
}

export type SupplierPaymentNoticeTaxBreakdown = {
  tax_rate: number
  taxable_amount: number
  tax_amount: number
}

export type SupplierPaymentNoticeDetail = {
  id: number
  number: string
  supplier_label: string
  closing_day_label: string
  closing_month_label: string
  period_label: string
  status: string
  status_label: string
  issued_at: string
  cancelled_at: string | null
  lines_count: number
  amount_excluding_tax: number
  tax_amount: number
  amount_including_tax: number
  cancellable: boolean
  lines: SupplierPaymentNoticeLine[]
  tax_breakdown: SupplierPaymentNoticeTaxBreakdown[]
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
// （金額・税率別内訳・操作可否はサーバー側の判定結果を表示するだけ）
export default function SupplierPaymentNoticeShowView({
  permissions,
  notice,
  errors,
  onCancel,
}: {
  permissions: ScreenPermissions
  notice: SupplierPaymentNoticeDetail
  errors: PageErrors
  onCancel: () => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Group gap="sm">
          <PageTitle>支払い通知 {notice.number}</PageTitle>
          <StatusBadge status={notice.status} label={notice.status_label} />
        </Group>
        <Button component={Link} href="/supplier_payment_notices" variant="subtle" color="gray">
          一覧に戻る
        </Button>
      </Group>

      {errText(errors.base) && (
        <Text size="sm" c="red" mb="md">
          {errText(errors.base)}
        </Text>
      )}

      <Paper withBorder radius="md" p="lg" mb="lg">
        <Stack gap="xs">
          <Text>仕入先: {notice.supplier_label}</Text>
          <Text>
            締め: {notice.closing_month_label}（締め日 {notice.closing_day_label}）
          </Text>
          <Text>請求期間: {notice.period_label}</Text>
          <Text>発行日時: {new Date(notice.issued_at).toLocaleString('ja-JP')}</Text>
          {notice.cancelled_at && (
            <Text>取消日時: {new Date(notice.cancelled_at).toLocaleString('ja-JP')}</Text>
          )}
          <Text>税抜金額: {formatNumber(notice.amount_excluding_tax)}円</Text>
          <Text>税額: {formatNumber(notice.tax_amount)}円</Text>
          <Text fw={700}>支払金額（税込）: {formatNumber(notice.amount_including_tax)}円</Text>
        </Stack>
        {permissions.update && notice.cancellable && (
          <Group mt="md">
            <Button color="red" variant="outline" onClick={onCancel}>
              支払い通知を取り消す
            </Button>
          </Group>
        )}
      </Paper>

      <Text fw={700} mb="sm">
        税率別内訳
      </Text>
      <Paper withBorder radius="md" style={{ overflow: 'hidden' }} mb="lg">
        <ScrollableTable striped verticalSpacing="sm">
          <Table.Thead>
            <Table.Tr>
              <Table.Th>税率</Table.Th>
              <Table.Th>課税対象額（税抜）</Table.Th>
              <Table.Th>税額</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {notice.tax_breakdown.map((row) => (
              <Table.Tr key={row.tax_rate}>
                <Table.Td>{row.tax_rate}%</Table.Td>
                <Table.Td>{formatNumber(row.taxable_amount)}円</Table.Td>
                <Table.Td>{formatNumber(row.tax_amount)}円</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      </Paper>

      <Text fw={700} mb="sm">
        明細（{notice.lines_count}件）
      </Text>
      <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
        <ScrollableTable striped highlightOnHover verticalSpacing="sm">
          <Table.Thead>
            <Table.Tr>
              <Table.Th>発注日</Table.Th>
              <Table.Th>発注番号</Table.Th>
              <Table.Th>納品先倉庫</Table.Th>
              <Table.Th>商品</Table.Th>
              <Table.Th>SKU</Table.Th>
              <Table.Th>数量</Table.Th>
              <Table.Th>単価（税抜）</Table.Th>
              <Table.Th>税率</Table.Th>
              <Table.Th>税抜金額</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {notice.lines.map((line) => (
              <Table.Tr key={line.id}>
                <Table.Td style={{ whiteSpace: 'nowrap' }}>{line.order_date}</Table.Td>
                <Table.Td style={{ whiteSpace: 'nowrap' }}>{line.order_number}</Table.Td>
                <Table.Td>{line.warehouse_label}</Table.Td>
                <Table.Td>{line.product_label}</Table.Td>
                <Table.Td>{line.sku}</Table.Td>
                <Table.Td>{formatNumber(line.quantity)}</Table.Td>
                <Table.Td>{formatNumber(line.unit_price)}円</Table.Td>
                <Table.Td>{line.tax_rate}%</Table.Td>
                <Table.Td>{formatNumber(line.amount_excluding_tax)}円</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      </Paper>
    </div>
  )
}
