import { Link } from '@inertiajs/react'
import { Anchor, NativeSelect, Paper, Table, Text, TextInput } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { ScrollableTable } from '../../components/ui'
import type { Pagination, ValueOption } from '../../types'

export type PaymentReceipt = {
  id: number
  unique_key: string
  order_number: string
  order_url: string | null
  amount_label: string
  received_at_label: string
  payment_method_label: string
  match_status_label: string
  match_reason_label: string | null
}

export type PaymentReceiptFilters = {
  payment_method: string
  date_from: string
  date_to: string
  match_status: string
}

export default function PaymentReceiptsIndexView({
  receipts,
  pagination,
  paymentMethods,
  matchStatuses,
  form,
  onFormChange,
  onSearch,
  onPageChange,
}: {
  receipts: PaymentReceipt[]
  pagination: Pagination
  paymentMethods: ValueOption[]
  matchStatuses: ValueOption[]
  form: PaymentReceiptFilters
  onFormChange: (form: PaymentReceiptFilters) => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">入金一覧</PageTitle>

      <SearchPanel onSearch={onSearch}>
        <NativeSelect
          label="支払い方法"
          value={form.payment_method}
          onChange={(e) => onFormChange({ ...form, payment_method: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...paymentMethods]}
        />
        <TextInput
          label="入金日（から）"
          type="date"
          value={form.date_from}
          onChange={(e) => onFormChange({ ...form, date_from: e.target.value })}
        />
        <TextInput
          label="入金日（まで）"
          type="date"
          value={form.date_to}
          onChange={(e) => onFormChange({ ...form, date_to: e.target.value })}
        />
        <NativeSelect
          label="照合状態"
          value={form.match_status}
          onChange={(e) => onFormChange({ ...form, match_status: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...matchStatuses]}
        />
      </SearchPanel>

      {receipts.length === 0 ? (
        <Text c="dimmed">入金データはありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>一意キー</Table.Th>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>金額</Table.Th>
                <Table.Th>入金日</Table.Th>
                <Table.Th>支払い方法</Table.Th>
                <Table.Th>照合状態</Table.Th>
                <Table.Th>不一致理由</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {receipts.map((receipt) => (
                <Table.Tr key={receipt.id}>
                  <Table.Td>{receipt.unique_key}</Table.Td>
                  <Table.Td>
                    {receipt.order_url ? (
                      <Anchor component={Link} href={receipt.order_url}>
                        {receipt.order_number}
                      </Anchor>
                    ) : (
                      receipt.order_number
                    )}
                  </Table.Td>
                  <Table.Td>{receipt.amount_label}</Table.Td>
                  <Table.Td>{receipt.received_at_label}</Table.Td>
                  <Table.Td>{receipt.payment_method_label}</Table.Td>
                  <Table.Td>{receipt.match_status_label}</Table.Td>
                  <Table.Td>{receipt.match_reason_label ?? '-'}</Table.Td>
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
