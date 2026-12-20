import { Link } from '@inertiajs/react'
import { Box, Button, Group, Image, NativeSelect, Paper, Table, Text } from '@mantine/core'
import { ImageOff, Plus } from 'lucide-react'
import TruckCallButton from '../../components/TruckCallButton'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, Pagination, ScreenPermissions, ValueOption } from '../../types'

export type Truck = {
  id: number
  vehicle_number: string
  registration_number: string
  vehicle_type: string
  capacity: number
  warehouse_label: string
  status_label: string
  inspection_due_on: string
  photo_url: string | null
  vehicle_terminal_id: number | null
  cumulative_mileage_km: number
}

export type TruckFilters = {
  warehouse_id: string
  status: string
}

export default function TrucksIndexView({
  permissions,
  trucks,
  pagination,
  filters,
  warehouses,
  statuses,
  voiceCallsEnabled,
  onFiltersChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  trucks: Truck[]
  pagination: Pagination
  filters: TruckFilters
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  voiceCallsEnabled: boolean
  onFiltersChange: (filters: TruckFilters) => void
  onSearch: () => void
  onDelete: (truck: Truck) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>トラックマスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/trucks/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      <SearchPanel onSearch={onSearch}>
        <NativeSelect
          label="状態"
          value={filters.status}
          data={[{ value: '', label: 'すべて' }, ...statuses]}
          onChange={(event) => onFiltersChange({ ...filters, status: event.currentTarget.value })}
        />
        <NativeSelect
          label="所属倉庫"
          value={filters.warehouse_id}
          data={selectOptions(warehouses, 'すべて')}
          onChange={(event) =>
            onFiltersChange({ ...filters, warehouse_id: event.currentTarget.value })
          }
        />
      </SearchPanel>
      {trucks.length === 0 ? (
        <Text c="dimmed">該当するトラックがありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>写真</Table.Th>
                <Table.Th>車両番号</Table.Th>
                <Table.Th>ナンバー</Table.Th>
                <Table.Th>車種</Table.Th>
                <Table.Th>積載量</Table.Th>
                <Table.Th>所属倉庫</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>車検期限</Table.Th>
                <Table.Th>累計走行距離（km）</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {trucks.map((truck) => (
                <Table.Tr key={truck.id}>
                  <Table.Td>
                    {truck.photo_url ? (
                      <Image src={truck.photo_url} alt="トラック写真" w={72} h={48} fit="cover" />
                    ) : (
                      <Box c="dimmed" aria-label="写真なし">
                        <ImageOff size={20} />
                      </Box>
                    )}
                  </Table.Td>
                  <Table.Td>{truck.vehicle_number}</Table.Td>
                  <Table.Td>{truck.registration_number}</Table.Td>
                  <Table.Td>{truck.vehicle_type}</Table.Td>
                  <Table.Td>{truck.capacity}</Table.Td>
                  <Table.Td>{truck.warehouse_label}</Table.Td>
                  <Table.Td>{truck.status_label}</Table.Td>
                  <Table.Td>{truck.inspection_due_on}</Table.Td>
                  <Table.Td>{truck.cumulative_mileage_km.toLocaleString()}</Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      {permissions.update && (
                        <TruckCallButton
                          truckId={truck.id}
                          terminalId={truck.vehicle_terminal_id}
                          enabled={voiceCallsEnabled}
                        />
                      )}
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/trucks/${truck.id}/edit`}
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
                          onClick={() => onDelete(truck)}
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
