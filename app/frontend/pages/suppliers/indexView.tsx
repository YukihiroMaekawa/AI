import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination } from '../../types'

export type Supplier = {
  id: number
  code: string
  name: string
  address: string
  usdt_payment_address: string
  solana_payment_address: string
  payment_testable: boolean
  ethereum_payment_address: string
  ethereum_payment_testable: boolean
  usdc_payment_testable: boolean
}

export type SupplierFilters = { code: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function SuppliersIndexView({
  suppliers,
  pagination,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPaymentTest,
  onEthereumPaymentTest,
  onUsdcPaymentTest,
  onPageChange,
}: {
  suppliers: Supplier[]
  pagination: Pagination
  form: SupplierFilters
  onFormChange: (form: SupplierFilters) => void
  onSearch: () => void
  onDelete: (supplier: Supplier) => void
  onPaymentTest: (supplier: Supplier) => void
  onEthereumPaymentTest: (supplier: Supplier, token: 'USDT' | 'USDC') => void
  onUsdcPaymentTest: (supplier: Supplier) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>仕入先マスター</PageTitle>
        <Button component={Link} href="/suppliers/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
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
                <Table.Th>USDT支払いアドレス（TRON）</Table.Th>
                <Table.Th>Solana支払いアドレス</Table.Th>
                <Table.Th>Ethereum支払いアドレス</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {suppliers.map((supplier) => (
                <Table.Tr key={supplier.id}>
                  <Table.Td>{supplier.code}</Table.Td>
                  <Table.Td>{supplier.name}</Table.Td>
                  <Table.Td>{supplier.address}</Table.Td>
                  <Table.Td>
                    <Text size="xs" style={{ wordBreak: 'break-all' }}>
                      {supplier.usdt_payment_address}
                    </Text>
                  </Table.Td>
                  <Table.Td>
                    <Text size="xs" style={{ wordBreak: 'break-all' }}>
                      {supplier.solana_payment_address}
                    </Text>
                  </Table.Td>
                  <Table.Td>
                    <Text size="xs" style={{ wordBreak: 'break-all' }}>
                      {supplier.ethereum_payment_address}
                    </Text>
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="wrap">
                      <Button
                        component={Link}
                        href={`/suppliers/${supplier.id}/edit`}
                        size="xs"
                        variant="subtle"
                      >
                        編集
                      </Button>
                      <Button
                        size="xs"
                        variant="subtle"
                        disabled={!supplier.payment_testable}
                        onClick={() => onPaymentTest(supplier)}
                      >
                        TRON USDT
                      </Button>
                      <Button
                        size="xs"
                        variant="subtle"
                        disabled={!supplier.usdc_payment_testable}
                        onClick={() => onUsdcPaymentTest(supplier)}
                      >
                        Solana USDC
                      </Button>
                      <Button
                        size="xs"
                        variant="subtle"
                        disabled={!supplier.ethereum_payment_testable}
                        onClick={() => onEthereumPaymentTest(supplier, 'USDT')}
                      >
                        Ethereum USDT
                      </Button>
                      <Button
                        size="xs"
                        variant="subtle"
                        disabled={!supplier.ethereum_payment_testable}
                        onClick={() => onEthereumPaymentTest(supplier, 'USDC')}
                      >
                        Ethereum USDC
                      </Button>
                      <Button
                        size="xs"
                        variant="subtle"
                        color="red"
                        onClick={() => onDelete(supplier)}
                      >
                        削除
                      </Button>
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
