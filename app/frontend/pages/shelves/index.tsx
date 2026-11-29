import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Table, Text, Title } from '@mantine/core'
import { Plus } from 'lucide-react'

type Shelf = { id: number; location_id: number; location_label: string; code: string; name: string }
type LocationOption = { id: number; label: string }

export default function ShelvesIndex({
  shelves,
  locations,
  filters,
}: {
  shelves: Shelf[]
  locations: LocationOption[]
  filters: { location_id: string }
}) {
  const destroy = (shelf: Shelf) => {
    if (window.confirm(`棚「${shelf.code}」を削除しますか？`)) {
      router.delete(`/shelves/${shelf.id}`)
    }
  }

  return (
    <div>
      <Head title="棚マスター" />
      <Group justify="space-between" mb="lg">
        <Title order={2}>棚マスター</Title>
        <Button component={Link} href="/shelves/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
      </Group>
      <NativeSelect
        label="ロケーションで絞り込み"
        mb="lg"
        style={{ maxWidth: 320 }}
        value={filters.location_id}
        onChange={(e) =>
          router.get('/shelves', { location_id: e.target.value }, { preserveState: true })
        }
        data={[
          { value: '', label: 'すべて' },
          ...locations.map((loc) => ({ value: String(loc.id), label: loc.label })),
        ]}
      />
      {shelves.length === 0 ? (
        <Text c="dimmed">棚が登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ロケーション</Table.Th>
                <Table.Th>棚コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {shelves.map((shelf) => (
                <Table.Tr key={shelf.id}>
                  <Table.Td>{shelf.location_label}</Table.Td>
                  <Table.Td>{shelf.code}</Table.Td>
                  <Table.Td>{shelf.name}</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      <Button component={Link} href={`/shelves/${shelf.id}/edit`} size="xs" variant="subtle">
                        編集
                      </Button>
                      <Button size="xs" variant="subtle" color="red" onClick={() => destroy(shelf)}>
                        削除
                      </Button>
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}
    </div>
  )
}
