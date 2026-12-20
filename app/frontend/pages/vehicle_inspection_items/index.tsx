import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { confirmAction } from '../../lib/confirm'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import type { Pagination } from '../../types'

type InspectionItem = { id: number; name: string; position: number; active: boolean }

export default function VehicleInspectionItemsIndex({
  vehicle_inspection_items,
  pagination,
}: {
  vehicle_inspection_items: InspectionItem[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('vehicle_inspection_items')
  const destroy = (item: InspectionItem) =>
    confirmAction(`点検項目「${item.name}」を削除しますか？`, () =>
      router.delete(`/vehicle_inspection_items/${item.id}`),
    )

  return (
    <div>
      <Head title="車両点検項目マスター" />
      <Group justify="space-between" mb="lg">
        <PageTitle>車両点検項目マスター</PageTitle>
        {permissions.create && (
          <Button
            component={Link}
            href="/vehicle_inspection_items/new"
            leftSection={<Plus size={16} />}
          >
            新規登録
          </Button>
        )}
      </Group>
      {vehicle_inspection_items.length === 0 ? (
        <Text c="dimmed">点検項目が登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>表示順</Table.Th>
                <Table.Th>点検項目</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {vehicle_inspection_items.map((item) => (
                <Table.Tr key={item.id}>
                  <Table.Td>{item.position}</Table.Td>
                  <Table.Td>{item.name}</Table.Td>
                  <Table.Td>{item.active ? '有効' : '無効'}</Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/vehicle_inspection_items/${item.id}/edit`}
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
                          onClick={() => destroy(item)}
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
      <Pager
        pagination={pagination}
        onPageChange={(page) => router.get('/vehicle_inspection_items', { page })}
      />
    </div>
  )
}
