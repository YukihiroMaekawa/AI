import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { Pagination, ScreenPermissions } from '../../types'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'

export type Warehouse = {
  id: number
  code: string
  name: string
  locations_count: number
  area_names: string[]
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function WarehousesIndexView({
  permissions,
  warehouses,
  onDelete,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  warehouses: Warehouse[]
  onDelete: (warehouse: Warehouse) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>倉庫マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/warehouses/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {warehouses.length === 0 ? (
        <Text c="dimmed">倉庫が登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>ロケーション数</Table.Th>
                <Table.Th>配送可能エリア</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {warehouses.map((warehouse) => (
                <Table.Tr key={warehouse.id}>
                  <Table.Td>{warehouse.code}</Table.Td>
                  <Table.Td>{warehouse.name}</Table.Td>
                  <Table.Td>{warehouse.locations_count}</Table.Td>
                  <Table.Td>{warehouse.area_names.join('、') || '未設定'}</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/warehouses/${warehouse.id}/edit`}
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
                          onClick={() => onDelete(warehouse)}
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
