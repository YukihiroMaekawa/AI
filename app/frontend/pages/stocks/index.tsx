import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'
import { Button, Group, NativeSelect, Paper, Stack, Table, Text, TextInput, Title } from '@mantine/core'
import { Plus, Search } from 'lucide-react'

type StockRow = {
  id: number
  location_label: string
  shelf_code: string
  shelf_name: string
  quantity: number
  allocated_quantity: number
  available_quantity: number
}
type Group = {
  product: { id: number; code: string; name: string }
  total_quantity: number
  stocks: StockRow[]
}
type Filters = { code: string; name: string; location_id: string }

export default function StocksIndex({
  groups,
  locations,
  filters,
}: {
  groups: Group[]
  locations: { id: number; label: string }[]
  filters: Filters
}) {
  const [form, setForm] = useState<Filters>(filters)

  const search = (e: React.FormEvent) => {
    e.preventDefault()
    router.get('/stocks', { ...form }, { preserveState: true })
  }

  const destroy = (row: StockRow) => {
    if (window.confirm('この在庫を削除しますか？')) {
      router.delete(`/stocks/${row.id}`)
    }
  }

  return (
    <div>
      <Head title="在庫管理" />
      <Group justify="space-between" mb="lg">
        <Title order={2}>在庫管理</Title>
        <Button component={Link} href="/stocks/new" leftSection={<Plus size={16} />}>
          在庫登録
        </Button>
      </Group>

      <Paper component="form" onSubmit={search} withBorder p="md" mb="lg" radius="md">
        <Group align="flex-end">
          <TextInput
            label="商品コード"
            value={form.code}
            onChange={(e) => setForm({ ...form, code: e.target.value })}
          />
          <TextInput
            label="商品名"
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
          />
          <NativeSelect
            label="ロケーション"
            value={form.location_id}
            onChange={(e) => setForm({ ...form, location_id: e.target.value })}
            data={[
              { value: '', label: 'すべて' },
              ...locations.map((loc) => ({ value: String(loc.id), label: loc.label })),
            ]}
          />
          <Button type="submit" variant="default" leftSection={<Search size={16} />}>
            検索
          </Button>
        </Group>
      </Paper>

      {groups.length === 0 ? (
        <Text c="dimmed">在庫が登録されていません</Text>
      ) : (
        <Stack gap="lg">
          {groups.map((group) => (
            <Paper key={group.product.id} withBorder radius="md" p="md">
              <Group justify="space-between" mb="sm">
                <Title order={4}>
                  {group.product.name}
                  <Text span size="sm" c="dimmed" ml="sm">
                    {group.product.code}
                  </Text>
                </Title>
                <Text size="sm">
                  合計{' '}
                  <Text span size="md" fw={700}>
                    {group.total_quantity}
                  </Text>{' '}
                  個
                </Text>
              </Group>
              <Table>
                <Table.Tbody>
                  {group.stocks.map((row) => (
                    <Table.Tr key={row.id}>
                      <Table.Td>{row.location_label}</Table.Td>
                      <Table.Td>
                        棚{row.shelf_code}
                        {row.shelf_name ? `（${row.shelf_name}）` : ''}
                      </Table.Td>
                      <Table.Td>
                        {row.quantity} 個
                        <Text span size="sm" c="dimmed" ml="sm">
                          （引当済 {row.allocated_quantity} / 引当可能 {row.available_quantity}）
                        </Text>
                      </Table.Td>
                      <Table.Td style={{ textAlign: 'right' }}>
                        <Group gap="xs" justify="flex-end">
                          <Button component={Link} href={`/stocks/${row.id}/edit`} size="xs" variant="subtle">
                            数量編集
                          </Button>
                          <Button size="xs" variant="subtle" color="red" onClick={() => destroy(row)}>
                            削除
                          </Button>
                        </Group>
                      </Table.Td>
                    </Table.Tr>
                  ))}
                </Table.Tbody>
              </Table>
            </Paper>
          ))}
        </Stack>
      )}
    </div>
  )
}
