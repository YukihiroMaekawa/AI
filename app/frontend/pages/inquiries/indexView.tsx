import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Badge, Button, Group, NativeSelect, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { formatDateTime } from '../../lib/format'
import { valueSelectOptions } from '../../lib/selectOptions'
import type { Pagination, ValueOption, StatusInfo, ScreenPermissions } from '../../types'

export type Inquiry = {
  id: number
  subject: string
  customer_name: string
  customer_contact: string | null
  category: string
  category_label: string
  order_id: number | null
  order_number: string | null
  related_order_number: string
  received_at: string
  updated_at: string
  startable: boolean
  completable: boolean
  returnable_to_unhandled: boolean
  reopenable: boolean
} & StatusInfo

export type InquiryFilters = {
  keyword: string
  status: string
  category: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない。
// 並び順・未対応件数などの判定はサーバー側の結果をそのまま表示する
export default function InquiriesIndexView({
  permissions,
  inquiries,
  pagination,
  statuses,
  categories,
  unhandledCount,
  form,
  onFormChange,
  onSearch,
  onPageChange,
}: {
  permissions: ScreenPermissions
  inquiries: Inquiry[]
  pagination: Pagination
  statuses: ValueOption[]
  categories: ValueOption[]
  unhandledCount: number
  form: InquiryFilters
  onFormChange: (form: InquiryFilters) => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Group gap="sm">
          <PageTitle>問い合わせ一覧</PageTitle>
          <Badge color={unhandledCount > 0 ? 'red' : 'gray'} variant="light" size="lg">
            未対応 {unhandledCount}件
          </Badge>
        </Group>
        {permissions.create && (
          <Button component={Link} href="/inquiries/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="キーワード"
          placeholder="件名・氏名・連絡先・注文番号"
          value={form.keyword}
          onChange={(e) => onFormChange({ ...form, keyword: e.target.value })}
        />
        <NativeSelect
          label="ステータス"
          value={form.status}
          onChange={(e) => onFormChange({ ...form, status: e.target.value })}
          data={valueSelectOptions(statuses, 'すべて')}
        />
        <NativeSelect
          label="分類"
          value={form.category}
          onChange={(e) => onFormChange({ ...form, category: e.target.value })}
          data={valueSelectOptions(categories, 'すべて')}
        />
      </SearchPanel>

      {inquiries.length === 0 ? (
        <Text c="dimmed">該当する問い合わせがありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>件名</Table.Th>
                <Table.Th>問い合わせ元</Table.Th>
                <Table.Th>分類</Table.Th>
                <Table.Th>関連注文</Table.Th>
                <Table.Th>ステータス</Table.Th>
                <Table.Th>受付日時</Table.Th>
                <Table.Th>最終更新日時</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {inquiries.map((inquiry) => (
                <Table.Tr key={inquiry.id}>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/inquiries/${inquiry.id}`}
                      size="xs"
                      variant="subtle"
                      px={0}
                    >
                      {inquiry.subject}
                    </Button>
                  </Table.Td>
                  <Table.Td>{inquiry.customer_name}</Table.Td>
                  <Table.Td>
                    <Badge variant="light" color="gray">
                      {inquiry.category_label}
                    </Badge>
                  </Table.Td>
                  <Table.Td>{inquiry.order_number ?? '-'}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={inquiry.status} label={inquiry.status_label} />
                  </Table.Td>
                  <Table.Td>{formatDateTime(inquiry.received_at)}</Table.Td>
                  <Table.Td>{formatDateTime(inquiry.updated_at)}</Table.Td>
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
