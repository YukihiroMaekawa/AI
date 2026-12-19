import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Table, Text, TextInput } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { ScrollableTable, StatusBadge } from '../../components/ui'
import { errText, formatNumber } from '../../lib/format'
import type {
  LabeledOption,
  PageErrors,
  Pagination,
  ScreenPermissions,
  ValueOption,
} from '../../types'

export type SupplierPaymentNotice = {
  id: number
  number: string
  supplier_label: string
  closing_day_label: string
  closing_month_label: string
  period_label: string
  status: string
  status_label: string
  issued_at: string
  lines_count: number
  amount_excluding_tax: number
  tax_amount: number
  amount_including_tax: number
}

export type SupplierPaymentNoticeFilters = {
  closing_month: string
  supplier_id: string
  status: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
// （締め期間・金額・状態ラベルはサーバー側が作り、ここは表示に徹する）
export default function SupplierPaymentNoticesIndexView({
  permissions,
  notices,
  pagination,
  suppliers,
  statuses,
  form,
  targetMonth,
  issueSupplierId,
  errors,
  onFormChange,
  onTargetMonthChange,
  onIssueSupplierChange,
  onIssue,
  onSearch,
  onPageChange,
}: {
  permissions: ScreenPermissions
  notices: SupplierPaymentNotice[]
  pagination: Pagination
  suppliers: LabeledOption[]
  statuses: ValueOption[]
  form: SupplierPaymentNoticeFilters
  targetMonth: string
  issueSupplierId: string
  errors: PageErrors
  onFormChange: (form: SupplierPaymentNoticeFilters) => void
  onTargetMonthChange: (month: string) => void
  onIssueSupplierChange: (supplierId: string) => void
  onIssue: () => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">請求管理</PageTitle>

      {permissions.create && (
        <Paper withBorder radius="md" p="lg" mb="lg">
          <Text fw={700} mb="sm">
            支払い通知を発行する（仕入先ごとの締め）
          </Text>
          {errText(errors.base) && (
            <Text size="sm" c="red" mb="sm">
              {errText(errors.base)}
            </Text>
          )}
          <Group align="flex-end">
            <TextInput
              label="対象月（締め日が属する月）"
              type="month"
              value={targetMonth}
              onChange={(e) => onTargetMonthChange(e.target.value)}
            />
            <NativeSelect
              label="仕入先"
              value={issueSupplierId}
              onChange={(e) => onIssueSupplierChange(e.target.value)}
              data={[
                { value: '', label: '全仕入先' },
                ...suppliers.map((supplier) => ({
                  value: String(supplier.id),
                  label: supplier.label,
                })),
              ]}
            />
            <Button onClick={onIssue} disabled={targetMonth === ''}>
              支払い通知を発行
            </Button>
          </Group>
          <Text size="sm" c="dimmed" mt="sm">
            仕入先マスターの締め日で区切った期間の仕入れ（完了した発注）を集計して発行します。
            締め日前・発行済みの仕入先は見送ります。
          </Text>
        </Paper>
      )}

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="対象月（締め日が属する月）"
          type="month"
          value={form.closing_month}
          onChange={(e) => onFormChange({ ...form, closing_month: e.target.value })}
        />
        <NativeSelect
          label="仕入先"
          value={form.supplier_id}
          onChange={(e) => onFormChange({ ...form, supplier_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...suppliers.map((supplier) => ({
              value: String(supplier.id),
              label: supplier.label,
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

      {notices.length === 0 ? (
        <Text c="dimmed">支払い通知はまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>支払い通知番号</Table.Th>
                <Table.Th>仕入先</Table.Th>
                <Table.Th>締め日</Table.Th>
                <Table.Th>請求期間</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>明細</Table.Th>
                <Table.Th>税抜金額</Table.Th>
                <Table.Th>税額</Table.Th>
                <Table.Th>支払金額（税込）</Table.Th>
                <Table.Th>発行日時</Table.Th>
                <Table.Th></Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {notices.map((notice) => (
                <Table.Tr key={notice.id}>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>{notice.number}</Table.Td>
                  <Table.Td>{notice.supplier_label}</Table.Td>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>
                    {notice.closing_month_label}（{notice.closing_day_label}）
                  </Table.Td>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>{notice.period_label}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={notice.status} label={notice.status_label} />
                  </Table.Td>
                  <Table.Td>{notice.lines_count}件</Table.Td>
                  <Table.Td>{formatNumber(notice.amount_excluding_tax)}円</Table.Td>
                  <Table.Td>{formatNumber(notice.tax_amount)}円</Table.Td>
                  <Table.Td>{formatNumber(notice.amount_including_tax)}円</Table.Td>
                  <Table.Td style={{ whiteSpace: 'nowrap' }}>
                    {new Date(notice.issued_at).toLocaleString('ja-JP')}
                  </Table.Td>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/supplier_payment_notices/${notice.id}`}
                      size="xs"
                    >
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
