import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'

type SalesUnit = {
  id: number
  code: string
  name: string
  tour_label: string
  sale_method: string
}

type Filters = { code: string; name: string }

export default function SalesUnitsIndex({
  sales_units,
  pagination,
  filters,
}: {
  sales_units: SalesUnit[]
  pagination: Pagination
  filters: Filters
}) {
  const permissions = useScreenPermissions('sales_units')
  const { form, setForm, search, movePage } = useListSearch('/sales_units', filters)
  const destroy = (salesUnit: SalesUnit) => {
    confirmAction(`販売単位「${salesUnit.name}」を削除しますか？`, () =>
      router.delete(`/sales_units/${salesUnit.id}`),
    )
  }

  return (
    <>
      <Head title="販売単位マスター" />
      <div>
        <Group justify="space-between" mb="lg">
          <PageTitle>販売単位マスター</PageTitle>
          {permissions.create && (
            <Button component={Link} href="/sales_units/new" leftSection={<Plus size={16} />}>
              新規登録
            </Button>
          )}
        </Group>
        <SearchPanel onSearch={search}>
          <TextInput
            label="販売単位コード"
            value={form.code}
            onChange={(event) => setForm({ ...form, code: event.target.value })}
          />
          <TextInput
            label="名称"
            value={form.name}
            onChange={(event) => setForm({ ...form, name: event.target.value })}
          />
        </SearchPanel>
        {sales_units.length === 0 ? (
          <Text c="dimmed">該当する販売単位がありません</Text>
        ) : (
          <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
            <ScrollableTable striped highlightOnHover verticalSpacing="sm">
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>ツアー</Table.Th>
                  <Table.Th>販売単位コード</Table.Th>
                  <Table.Th>名称</Table.Th>
                  <Table.Th>販売方法</Table.Th>
                  <Table.Th>操作</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {sales_units.map((salesUnit) => (
                  <Table.Tr key={salesUnit.id}>
                    <Table.Td>{salesUnit.tour_label}</Table.Td>
                    <Table.Td>{salesUnit.code}</Table.Td>
                    <Table.Td>{salesUnit.name}</Table.Td>
                    <Table.Td>{salesUnit.sale_method === 'lottery' ? '抽選' : '先着'}</Table.Td>
                    <Table.Td>
                      <Group gap={2} wrap="nowrap">
                        {permissions.update && (
                          <Button
                            component={Link}
                            href={`/sales_units/${salesUnit.id}/edit`}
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
                            onClick={() => destroy(salesUnit)}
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
        <Pager pagination={pagination} onPageChange={movePage} />
      </div>
    </>
  )
}
