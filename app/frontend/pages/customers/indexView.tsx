import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { formatNumber } from '../../lib/format'
import type { Pagination, ScreenPermissions } from '../../types'

export type Customer = {
  id: number
  code: string
  name: string
  address: string
  phone: string
  email: string
  point_balance: number
  // 返品時の付与取消で残高が不足した未回収分（将来の付与等から相殺）
  point_revocation_debt: number
  orders_count: number
  rank: number
  rank_label: string
  point_rate_percent: number
  cumulative_purchase_amount: number
}

export type CustomerFilters = { code: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function CustomersIndexView({
  permissions,
  customers,
  pagination,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  customers: Customer[]
  pagination: Pagination
  form: CustomerFilters
  onFormChange: (form: CustomerFilters) => void
  onSearch: () => void
  onDelete: (customer: Customer) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>顧客マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/customers/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="顧客コード"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="顧客名"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {customers.length === 0 ? (
        <Text c="dimmed">該当する顧客がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>顧客コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>住所</Table.Th>
                <Table.Th>電話</Table.Th>
                <Table.Th>メール</Table.Th>
                <Table.Th>ポイント残高</Table.Th>
                <Table.Th>ランク</Table.Th>
                <Table.Th>累計購入金額</Table.Th>
                <Table.Th>注文件数</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customers.map((customer) => (
                <Table.Tr key={customer.id}>
                  <Table.Td>{customer.code}</Table.Td>
                  <Table.Td>{customer.name}</Table.Td>
                  <Table.Td>{customer.address}</Table.Td>
                  <Table.Td>{customer.phone}</Table.Td>
                  <Table.Td>{customer.email}</Table.Td>
                  <Table.Td>{formatNumber(customer.point_balance)}pt</Table.Td>
                  <Table.Td>
                    {customer.rank_label}（還元率{customer.point_rate_percent}%）
                  </Table.Td>
                  <Table.Td>{formatNumber(customer.cumulative_purchase_amount)}円</Table.Td>
                  <Table.Td>{formatNumber(customer.orders_count)}</Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      <Button
                        component={Link}
                        href={`/customers/${customer.id}`}
                        size="xs"
                        variant="subtle"
                      >
                        詳細
                      </Button>
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/customers/${customer.id}/edit`}
                          size="xs"
                          variant="subtle"
                        >
                          編集
                        </Button>
                      )}
                      {permissions.destroy && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onDelete(customer)}
                        >
                          削除
                        </Button>
                      )}
                    </Group>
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
