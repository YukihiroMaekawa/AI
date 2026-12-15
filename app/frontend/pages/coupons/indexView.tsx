import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Alert, Badge, Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ScreenPermissions } from '../../types'

export type Coupon = {
  id: number
  code: string
  name: string
  discount_label: string
  period_label: string
  status_label: string
  target_label: string
  product_labels: string[]
  usage_count: number
}

export type CouponFilters = { code: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function CouponsIndexView({
  permissions,
  coupons,
  pagination,
  form,
  errorText,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  coupons: Coupon[]
  pagination: Pagination
  form: CouponFilters
  errorText?: string
  onFormChange: (form: CouponFilters) => void
  onSearch: () => void
  onDelete: (coupon: Coupon) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>クーポン</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/coupons/new" leftSection={<Plus size={16} />}>
            クーポンを発行
          </Button>
        )}
      </Group>

      {errorText && (
        <Alert color="red" mb="md" title="削除できませんでした">
          {errorText}
        </Alert>
      )}

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="クーポン番号"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="名称"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {coupons.length === 0 ? (
        <Text c="dimmed">該当するクーポンがありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>クーポン番号</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>割引</Table.Th>
                <Table.Th>有効期間</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>対象顧客</Table.Th>
                <Table.Th>クーポン商品</Table.Th>
                <Table.Th>利用件数</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {coupons.map((coupon) => (
                <Table.Tr key={coupon.id}>
                  <Table.Td>{coupon.code}</Table.Td>
                  <Table.Td>{coupon.name}</Table.Td>
                  <Table.Td>{coupon.discount_label}</Table.Td>
                  <Table.Td>{coupon.period_label}</Table.Td>
                  <Table.Td>
                    <Badge size="sm" variant="light">
                      {coupon.status_label}
                    </Badge>
                  </Table.Td>
                  <Table.Td>{coupon.target_label}</Table.Td>
                  <Table.Td>
                    {coupon.product_labels.length > 0 ? coupon.product_labels.join('、') : '−'}
                  </Table.Td>
                  <Table.Td>{coupon.usage_count}件</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/coupons/${coupon.id}/edit`}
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
                          onClick={() => onDelete(coupon)}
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
