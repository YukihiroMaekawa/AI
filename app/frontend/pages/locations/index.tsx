import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text, Title } from '@mantine/core'
import { Plus } from 'lucide-react'

type Location = { id: number; code: string; name: string; shelves_count: number }

export default function LocationsIndex({ locations }: { locations: Location[] }) {
  const destroy = (location: Location) => {
    if (window.confirm(`ロケーション「${location.name}」を削除しますか？`)) {
      router.delete(`/locations/${location.id}`)
    }
  }

  return (
    <div>
      <Head title="ロケーションマスター" />
      <Group justify="space-between" mb="lg">
        <Title order={2}>ロケーションマスター</Title>
        <Button component={Link} href="/locations/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
      </Group>
      {locations.length === 0 ? (
        <Text c="dimmed">ロケーションが登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>棚の数</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {locations.map((location) => (
                <Table.Tr key={location.id}>
                  <Table.Td>{location.code}</Table.Td>
                  <Table.Td>{location.name}</Table.Td>
                  <Table.Td>{location.shelves_count}</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      <Button component={Link} href={`/locations/${location.id}/edit`} size="xs" variant="subtle">
                        編集
                      </Button>
                      <Button size="xs" variant="subtle" color="red" onClick={() => destroy(location)}>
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
