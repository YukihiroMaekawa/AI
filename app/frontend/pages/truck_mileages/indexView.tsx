import {
  Alert,
  Button,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Table,
  Text,
  TextInput,
} from '@mantine/core'
import { AlertCircle, RefreshCw } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import { errText } from '../../lib/format'
import type { PageErrors, ScreenPermissions } from '../../types'

export type MileageFilters = { month: string; truck_id: string }

export type MileageEntry = {
  id: number
  truck_id: number
  vehicle_number: string
  mileage_date: string
  entry_type: string
  entry_type_label: string
  distance_km: number
  note: string | null
}

export type TruckMileage = {
  id: number
  vehicle_number: string
  cumulative_mileage_km: number
  initialized: boolean
}

export default function TruckMileagesIndexView({
  trucks,
  entries,
  monthlyMileages,
  dailyMileages,
  filters,
  selectedTruck,
  truckId,
  initialTruckId,
  mileageDate,
  initialDistance,
  adjustment,
  note,
  errors,
  permissions,
  onFiltersChange,
  onTruckChange,
  onInitialTruckChange,
  onMileageDateChange,
  onInitialDistanceChange,
  onAdjustmentChange,
  onNoteChange,
  onSearch,
  onInitialize,
  onSynchronize,
  onAdjust,
}: {
  trucks: TruckMileage[]
  entries: MileageEntry[]
  monthlyMileages: { id: number; vehicle_number: string; monthly_distance_km: number }[]
  dailyMileages: { truck_id: number; mileage_date: string; distance_km: number }[]
  filters: MileageFilters
  selectedTruck: TruckMileage | undefined
  truckId: string
  initialTruckId: string
  mileageDate: string
  initialDistance: string
  adjustment: string
  note: string
  errors: PageErrors
  permissions: ScreenPermissions
  onFiltersChange: (filters: MileageFilters) => void
  onTruckChange: (value: string) => void
  onInitialTruckChange: (value: string) => void
  onMileageDateChange: (value: string) => void
  onInitialDistanceChange: (value: string) => void
  onAdjustmentChange: (value: string) => void
  onNoteChange: (value: string) => void
  onSearch: () => void
  onInitialize: () => void
  onSynchronize: () => void
  onAdjust: () => void
}) {
  const truckOptions = trucks.map((truck) => ({
    value: String(truck.id),
    label: truck.vehicle_number,
  }))
  const uninitializedTruckOptions = trucks
    .filter((truck) => !truck.initialized)
    .map((truck) => ({ value: String(truck.id), label: truck.vehicle_number }))
  const visibleEntries = entries.filter(
    (entry) => !filters.truck_id || entry.truck_id === Number(filters.truck_id),
  )
  const visibleDailyMileages = dailyMileages.filter(
    (daily) => !filters.truck_id || daily.truck_id === Number(filters.truck_id),
  )
  const errorMessage = Object.values(errors)
    .map(errText)
    .filter((message): message is string => Boolean(message))
    .join('、')

  return (
    <div>
      <PageTitle mb="lg">トラック走行距離</PageTitle>
      {errorMessage && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="md">
          {errorMessage}
        </Alert>
      )}
      <Paper withBorder p="md" radius="md" mb="lg">
        <Group align="end">
          <TextInput
            type="month"
            label="対象月"
            value={filters.month}
            onChange={(event) => onFiltersChange({ ...filters, month: event.currentTarget.value })}
          />
          <NativeSelect
            label="日別履歴のトラック"
            value={filters.truck_id}
            data={[{ value: '', label: 'すべてのトラック' }, ...truckOptions]}
            onChange={(event) =>
              onFiltersChange({ ...filters, truck_id: event.currentTarget.value })
            }
          />
          <Button onClick={onSearch}>表示</Button>
        </Group>
      </Paper>
      {permissions.create && trucks.some((truck) => !truck.initialized) && (
        <Paper withBorder p="md" radius="md" mb="lg">
          <Text fw={600} mb="sm">
            初期走行距離の登録
          </Text>
          <Group align="end">
            <NativeSelect
              label="初期登録するトラック"
              value={initialTruckId}
              data={uninitializedTruckOptions}
              onChange={(event) => onInitialTruckChange(event.currentTarget.value)}
            />
            <NumberInput
              label="現在の走行距離（km）"
              min={0}
              decimalScale={3}
              value={initialDistance}
              onChange={(value) => onInitialDistanceChange(String(value))}
            />
            <Button onClick={onInitialize} disabled={!initialTruckId}>
              初期値を登録
            </Button>
          </Group>
        </Paper>
      )}
      {(permissions.update || permissions.create) && selectedTruck?.initialized && (
        <Paper withBorder p="md" radius="md" mb="lg">
          <Text fw={600} mb="sm">
            走行距離の反映・補正
          </Text>
          <Group align="end">
            <NativeSelect
              label="操作対象のトラック"
              value={truckId}
              data={truckOptions}
              onChange={(event) => onTruckChange(event.currentTarget.value)}
            />
            <TextInput
              type="date"
              label="対象日"
              value={mileageDate}
              onChange={(event) => onMileageDateChange(event.currentTarget.value)}
            />
            {permissions.update && (
              <Button
                leftSection={<RefreshCw size={16} />}
                onClick={onSynchronize}
                disabled={!mileageDate}
              >
                位置情報から反映
              </Button>
            )}
            {permissions.create && (
              <>
                <NumberInput
                  label="補正距離（km、増減）"
                  description="マイナス値で減算できます"
                  decimalScale={3}
                  value={adjustment}
                  onChange={(value) => onAdjustmentChange(String(value))}
                />
                <TextInput
                  label="補正理由"
                  value={note}
                  onChange={(event) => onNoteChange(event.currentTarget.value)}
                />
                <Button onClick={onAdjust} disabled={!mileageDate || !note.trim()}>
                  補正を記録
                </Button>
              </>
            )}
          </Group>
        </Paper>
      )}
      <Text fw={600} mb="xs">
        トラック別の月間走行距離（km）
      </Text>
      <Paper withBorder radius="md" style={{ overflow: 'hidden' }} mb="lg">
        <Table striped>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>車両番号</Table.Th>
              <Table.Th>累計走行距離（km）</Table.Th>
              <Table.Th>{filters.month} の走行距離（km）</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {monthlyMileages.map((truck) => {
              const details = trucks.find((item) => item.id === truck.id)
              return (
                <Table.Tr key={truck.id}>
                  <Table.Td>{truck.vehicle_number}</Table.Td>
                  <Table.Td>
                    {Number(details?.cumulative_mileage_km ?? 0).toLocaleString()}
                  </Table.Td>
                  <Table.Td>{Number(truck.monthly_distance_km).toLocaleString()}</Table.Td>
                </Table.Tr>
              )
            })}
          </Table.Tbody>
        </Table>
      </Paper>
      <Text fw={600} mb="xs">
        日別走行距離（km）
      </Text>
      <Paper withBorder radius="md" style={{ overflow: 'hidden' }} mb="lg">
        <Table striped>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>日付</Table.Th>
              <Table.Th>車両番号</Table.Th>
              <Table.Th>走行距離（km）</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {visibleDailyMileages.map((daily) => (
              <Table.Tr key={`${daily.truck_id}-${daily.mileage_date}`}>
                <Table.Td>{daily.mileage_date}</Table.Td>
                <Table.Td>
                  {trucks.find((truck) => truck.id === daily.truck_id)?.vehicle_number}
                </Table.Td>
                <Table.Td>{Number(daily.distance_km).toLocaleString()}</Table.Td>
              </Table.Tr>
            ))}
            {visibleDailyMileages.length === 0 && (
              <Table.Tr>
                <Table.Td colSpan={3}>
                  <Text c="dimmed">この月の走行履歴はありません</Text>
                </Table.Td>
              </Table.Tr>
            )}
          </Table.Tbody>
        </Table>
      </Paper>
      <Text fw={600} mb="xs">
        距離履歴・補正理由
      </Text>
      <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
        <Table striped>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>日付</Table.Th>
              <Table.Th>車両番号</Table.Th>
              <Table.Th>区分</Table.Th>
              <Table.Th>距離（km）</Table.Th>
              <Table.Th>補正理由</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {visibleEntries.map((entry) => (
              <Table.Tr key={entry.id}>
                <Table.Td>{entry.mileage_date}</Table.Td>
                <Table.Td>{entry.vehicle_number}</Table.Td>
                <Table.Td>{entry.entry_type_label}</Table.Td>
                <Table.Td>{Number(entry.distance_km).toLocaleString()}</Table.Td>
                <Table.Td>{entry.note}</Table.Td>
              </Table.Tr>
            ))}
            {visibleEntries.length === 0 && (
              <Table.Tr>
                <Table.Td colSpan={5}>
                  <Text c="dimmed">該当する距離履歴はありません</Text>
                </Table.Td>
              </Table.Tr>
            )}
          </Table.Tbody>
        </Table>
      </Paper>
    </div>
  )
}
