import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Badge, Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ScreenPermissions } from '../../types'

export type ProductPlan = {
  id: number
  code: string
  name: string
  sales_period_label: string
  sellable: boolean
  artist_label: string | null
  sales_unit_label: string | null
  sales_type_label: string
  ticket_issuance_method_label: string | null
}

export type ProductPlanFilters = { code: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ProductPlansIndexView({
  permissions,
  productPlans,
  pagination,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  productPlans: ProductPlan[]
  pagination: Pagination
  form: ProductPlanFilters
  onFormChange: (form: ProductPlanFilters) => void
  onSearch: () => void
  onDelete: (plan: ProductPlan) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>商品企画マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/product_plans/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="企画コード"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="名称"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {productPlans.length === 0 ? (
        <Text c="dimmed">該当する商品企画がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>企画コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>アーティスト</Table.Th>
                <Table.Th>販売単位</Table.Th>
                <Table.Th>販売区分・発券方式</Table.Th>
                <Table.Th>販売期間</Table.Th>
                <Table.Th>販売可否</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {productPlans.map((plan) => (
                <Table.Tr key={plan.id}>
                  <Table.Td>{plan.code}</Table.Td>
                  <Table.Td>{plan.name}</Table.Td>
                  <Table.Td>{plan.artist_label ?? '−'}</Table.Td>
                  <Table.Td>{plan.sales_unit_label ?? '−'}</Table.Td>
                  <Table.Td>
                    {plan.sales_type_label}
                    {plan.ticket_issuance_method_label && ` / ${plan.ticket_issuance_method_label}`}
                  </Table.Td>
                  <Table.Td>{plan.sales_period_label}</Table.Td>
                  <Table.Td>
                    {plan.sellable ? (
                      <Badge size="xs" color="green">
                        販売中
                      </Badge>
                    ) : (
                      <Badge size="xs" color="red">
                        期間外
                      </Badge>
                    )}
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/product_plans/${plan.id}/edit`}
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
                          onClick={() => onDelete(plan)}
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
