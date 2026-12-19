import { Link } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import type { Pagination, ScreenPermissions } from '../../types'

export type Area = { id: number; name: string; components: string[] }

export default function AreasIndexView({
  permissions,
  areas,
  pagination,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  areas: Area[]
  pagination: Pagination
  onDelete: (area: Area) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>エリアマスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/areas/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {areas.length === 0 ? (
        <Text c="dimmed">エリアが登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>エリア名</Table.Th>
                <Table.Th>都道府県・市区町村</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {areas.map((area) => (
                <Table.Tr key={area.id}>
                  <Table.Td>{area.name}</Table.Td>
                  <Table.Td>{area.components.join('、')}</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/areas/${area.id}/edit`}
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
                          onClick={() => onDelete(area)}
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
