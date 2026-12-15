import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { Button, Group, NativeSelect, Paper, Table, Text } from '@mantine/core'
import { Plus, QrCode } from 'lucide-react'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, Pagination, ScreenPermissions } from '../../types'

export type Shelf = {
  id: number
  location_id: number
  location_label: string
  code: string
  name: string
}
export type LocationOption = LabeledOption

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ShelvesIndexView({
  permissions,
  shelves,
  locations,
  filters,
  onFilterChange,
  onDelete,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  shelves: Shelf[]
  locations: LocationOption[]
  filters: { location_id: string }
  onFilterChange: (locationId: string) => void
  onDelete: (shelf: Shelf) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>棚マスター</PageTitle>
        <Group gap="xs">
          <Button
            component={Link}
            href="/shelves/qr_labels"
            variant="default"
            leftSection={<QrCode size={16} />}
          >
            棚QRラベル
          </Button>
          {permissions.create && (
            <Button component={Link} href="/shelves/new" leftSection={<Plus size={16} />}>
              新規登録
            </Button>
          )}
        </Group>
      </Group>
      <NativeSelect
        label="ロケーションで絞り込み"
        mb="lg"
        style={{ maxWidth: 320 }}
        value={filters.location_id}
        onChange={(e) => onFilterChange(e.target.value)}
        data={selectOptions(locations, 'すべて')}
      />
      {shelves.length === 0 ? (
        <Text c="dimmed">棚が登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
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
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/shelves/${shelf.id}/edit`}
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
                          onClick={() => onDelete(shelf)}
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
