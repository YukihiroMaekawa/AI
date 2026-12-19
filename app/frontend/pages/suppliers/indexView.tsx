import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, Stack, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ScreenPermissions } from '../../types'

export type PaymentDestination = {
  id: number
  currency: string
  address: string
  network: string
  label: string
}

export type Supplier = {
  id: number
  code: string
  name: string
  address: string
  closing_day_label: string
  payment_destinations: PaymentDestination[]
}

export type SupplierFilters = { code: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function SuppliersIndexView({
  permissions,
  suppliers,
  pagination,
  form,
  sendingDestinationId,
  onFormChange,
  onSearch,
  onDelete,
  onPaymentTest,
  onPageChange,
}: {
  permissions: ScreenPermissions
  suppliers: Supplier[]
  pagination: Pagination
  form: SupplierFilters
  sendingDestinationId: number | null
  onFormChange: (form: SupplierFilters) => void
  onSearch: () => void
  onDelete: (supplier: Supplier) => void
  onPaymentTest: (supplier: Supplier, destination: PaymentDestination) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>仕入先マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/suppliers/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="仕入先コード"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="仕入先名"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {suppliers.length === 0 ? (
        <Text c="dimmed">該当する仕入先がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>仕入先コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>住所</Table.Th>
                <Table.Th>締め日</Table.Th>
                <Table.Th>支払い先</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {suppliers.map((supplier) => (
                <Table.Tr key={supplier.id}>
                  <Table.Td>{supplier.code}</Table.Td>
                  <Table.Td>{supplier.name}</Table.Td>
                  <Table.Td>{supplier.address}</Table.Td>
                  <Table.Td>{supplier.closing_day_label}</Table.Td>
                  <Table.Td>
                    <Stack gap={4}>
                      {supplier.payment_destinations.map((destination) => (
                        <Group key={destination.id} gap="xs" wrap="nowrap">
                          <Text size="sm">
                            {destination.network} ・ {destination.label}
                          </Text>
                          {permissions.update && (
                            <Button
                              size="xs"
                              variant="subtle"
                              loading={sendingDestinationId === destination.id}
                              disabled={sendingDestinationId !== null}
                              onClick={() => onPaymentTest(supplier, destination)}
                            >
                              支払いテスト
                            </Button>
                          )}
                        </Group>
                      ))}
                    </Stack>
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="wrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/suppliers/${supplier.id}/edit`}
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
                          onClick={() => onDelete(supplier)}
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
