import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { Pagination, ScreenPermissions } from '../../types'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'

export type Location = {
  id: number
  code: string
  name: string
  priority: number
  shelves_count: number
  warehouse_label: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function LocationsIndexView({
  permissions,
  locations,
  onDelete,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  locations: Location[]
  onDelete: (location: Location) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>ロケーションマスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/locations/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {locations.length === 0 ? (
        <Text c="dimmed">ロケーションが登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>倉庫</Table.Th>
                <Table.Th>コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>優先順位</Table.Th>
                <Table.Th>棚の数</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {locations.map((location) => (
                <Table.Tr key={location.id}>
                  <Table.Td>{location.warehouse_label}</Table.Td>
                  <Table.Td>{location.code}</Table.Td>
                  <Table.Td>{location.name}</Table.Td>
                  <Table.Td>{location.priority}</Table.Td>
                  <Table.Td>{location.shelves_count}</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/locations/${location.id}/edit`}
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
                          onClick={() => onDelete(location)}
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
