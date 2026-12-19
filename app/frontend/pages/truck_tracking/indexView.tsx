import { Link } from '@inertiajs/react'
import {
  Badge,
  Button,
  Group,
  NativeSelect,
  Paper,
  Stack,
  Table,
  Text,
  TextInput,
} from '@mantine/core'
import TruckCallButton from '../../components/TruckCallButton'
import PageTitle from '../../components/PageTitle'
import { ScrollableTable } from '../../components/ui'
import type { ScreenPermissions } from '../../types'

export type TrackPoint = {
  latitude: number
  longitude: number
  recorded_at: string
}

export type Truck = {
  id: number
  vehicle_number: string
  driver_name: string | null
  warehouse_label: string
  vehicle_terminal_id: number | null
  status: string
  status_color: string
  latitude: number | null
  longitude: number | null
  last_updated_at: string | null
}

export type TruckTrackingFilters = {
  truck_id: string
  from: string
  to: string
}

const statusColor = (color: string) => {
  const colors: Record<string, string> = {
    green: 'green',
    yellow: 'yellow',
    gray: 'gray',
  }
  return colors[color] ?? 'gray'
}

function TrackingMap({ trucks, history }: { trucks: Truck[]; history: TrackPoint[] }) {
  const currentPositions = trucks.filter(
    (truck): truck is Truck & { latitude: number; longitude: number } =>
      truck.latitude !== null && truck.longitude !== null,
  )
  const plottedPoints = [
    ...currentPositions.map(({ latitude, longitude }) => ({ latitude, longitude })),
    ...history,
  ]

  if (plottedPoints.length === 0) {
    return (
      <Paper withBorder p="xl" radius="md" h={360}>
        <Group justify="center" h="100%">
          <Text c="dimmed">現在位置・軌跡はありません</Text>
        </Group>
      </Paper>
    )
  }

  const latitudes = plottedPoints.map((point) => point.latitude)
  const longitudes = plottedPoints.map((point) => point.longitude)
  const latitudePadding = Math.max((Math.max(...latitudes) - Math.min(...latitudes)) * 0.15, 0.01)
  const longitudePadding = Math.max(
    (Math.max(...longitudes) - Math.min(...longitudes)) * 0.15,
    0.01,
  )
  const minLatitude = Math.min(...latitudes) - latitudePadding
  const maxLatitude = Math.max(...latitudes) + latitudePadding
  const minLongitude = Math.min(...longitudes) - longitudePadding
  const maxLongitude = Math.max(...longitudes) + longitudePadding
  const project = (point: { latitude: number; longitude: number }) => ({
    x: 70 + ((point.longitude - minLongitude) / (maxLongitude - minLongitude)) * 860,
    y: 30 + ((maxLatitude - point.latitude) / (maxLatitude - minLatitude)) * 420,
  })
  const route = history.map(project)

  return (
    <Paper withBorder p="md" radius="md">
      <Stack gap="xs">
        <svg
          aria-label="現在位置と選択トラックの軌跡を示す緯度経度マップ"
          role="img"
          viewBox="0 0 1000 480"
          style={{ width: '100%', height: 360, background: 'var(--mantine-color-gray-0)' }}
        >
          {[0, 1, 2, 3, 4].map((line) => (
            <g key={line} stroke="var(--mantine-color-gray-3)" strokeWidth="1">
              <line x1={70 + line * 215} y1="30" x2={70 + line * 215} y2="450" />
              <line x1="70" y1={30 + line * 105} x2="930" y2={30 + line * 105} />
            </g>
          ))}
          {route.length > 1 && (
            <polyline
              points={route.map(({ x, y }) => `${x},${y}`).join(' ')}
              fill="none"
              stroke="var(--mantine-color-blue-7)"
              strokeWidth="5"
              strokeLinejoin="round"
              strokeLinecap="round"
            />
          )}
          {route.map((point, index) => (
            <circle
              key={`${history[index].recorded_at}-${index}`}
              cx={point.x}
              cy={point.y}
              r="4"
              fill="var(--mantine-color-blue-7)"
            />
          ))}
          {currentPositions.map((truck) => {
            const point = project(truck)
            return (
              <g key={truck.id}>
                <circle
                  cx={point.x}
                  cy={point.y}
                  r="11"
                  fill={`var(--mantine-color-${statusColor(truck.status_color)}-6)`}
                  stroke="white"
                  strokeWidth="3"
                />
                <text x={point.x + 15} y={point.y + 5} fontSize="16" fontWeight="600">
                  {truck.vehicle_number}
                </text>
              </g>
            )
          })}
        </svg>
        <Group justify="space-between">
          <Text size="xs" c="dimmed">
            緯度 {minLatitude.toFixed(4)}° 〜 {maxLatitude.toFixed(4)}°
          </Text>
          <Text size="xs" c="dimmed">
            経度 {minLongitude.toFixed(4)}° 〜 {maxLongitude.toFixed(4)}°
          </Text>
        </Group>
      </Stack>
    </Paper>
  )
}

export default function TruckTrackingIndexView({
  trucks,
  history,
  filters,
  selectedTruckId,
  historyEnabled,
  historyError,
  permissions,
  truckUpdateAllowed,
  messageReadAllowed,
  voiceCallsEnabled,
  onFiltersChange,
  onSearch,
}: {
  trucks: Truck[]
  history: TrackPoint[]
  filters: TruckTrackingFilters
  selectedTruckId: number | null
  historyEnabled: boolean
  historyError: string | null
  permissions: ScreenPermissions
  truckUpdateAllowed: boolean
  messageReadAllowed: boolean
  voiceCallsEnabled: boolean
  onFiltersChange: (filters: TruckTrackingFilters) => void
  onSearch: () => void
}) {
  return (
    <div>
      <PageTitle mb="lg">運行管理</PageTitle>
      <Paper withBorder p="md" mb="lg" radius="md">
        <Group align="end">
          <NativeSelect
            label="軌跡を表示するトラック"
            value={filters.truck_id}
            data={[
              { value: '', label: '選択してください' },
              ...trucks.map((truck) => ({
                value: String(truck.id),
                label: `${truck.vehicle_number} / ${truck.warehouse_label}`,
              })),
            ]}
            onChange={(event) =>
              onFiltersChange({ ...filters, truck_id: event.currentTarget.value })
            }
          />
          <TextInput
            label="開始日時"
            type="datetime-local"
            value={filters.from}
            onChange={(event) => onFiltersChange({ ...filters, from: event.currentTarget.value })}
          />
          <TextInput
            label="終了日時"
            type="datetime-local"
            value={filters.to}
            onChange={(event) => onFiltersChange({ ...filters, to: event.currentTarget.value })}
          />
          <Button onClick={onSearch} disabled={!permissions.read}>
            軌跡を検索
          </Button>
        </Group>
        {!historyEnabled && (
          <Text size="sm" c="dimmed" mt="sm">
            DynamoDBが未設定のため、軌跡は表示されません
          </Text>
        )}
        {historyError && (
          <Text size="sm" c="red" mt="sm" role="alert">
            {historyError}
          </Text>
        )}
      </Paper>

      <TrackingMap trucks={trucks} history={selectedTruckId ? history : []} />

      <Paper withBorder mt="lg" radius="md" style={{ overflow: 'hidden' }}>
        <ScrollableTable striped highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>車両番号</Table.Th>
              <Table.Th>ドライバー</Table.Th>
              <Table.Th>所属倉庫</Table.Th>
              <Table.Th>状態</Table.Th>
              <Table.Th>最終更新時刻</Table.Th>
              <Table.Th>操作</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {trucks.map((truck) => (
              <Table.Tr key={truck.id}>
                <Table.Td>{truck.vehicle_number}</Table.Td>
                <Table.Td>{truck.driver_name || '—'}</Table.Td>
                <Table.Td>{truck.warehouse_label}</Table.Td>
                <Table.Td>
                  <Badge color={statusColor(truck.status_color)}>{truck.status}</Badge>
                </Table.Td>
                <Table.Td>
                  {truck.last_updated_at ? new Date(truck.last_updated_at).toLocaleString() : '—'}
                </Table.Td>
                <Table.Td>
                  <Group gap="xs" wrap="nowrap">
                    {messageReadAllowed && truck.vehicle_terminal_id && (
                      <Button
                        component={Link}
                        href={`/truck_messages?vehicle_terminal_id=${truck.vehicle_terminal_id}`}
                        size="xs"
                        variant="subtle"
                      >
                        メッセージ
                      </Button>
                    )}
                    {truckUpdateAllowed && truck.vehicle_terminal_id && (
                      <TruckCallButton
                        truckId={truck.id}
                        terminalId={truck.vehicle_terminal_id}
                        enabled={voiceCallsEnabled}
                      />
                    )}
                  </Group>
                </Table.Td>
              </Table.Tr>
            ))}
            {trucks.length === 0 && (
              <Table.Tr>
                <Table.Td colSpan={6}>
                  <Text c="dimmed" ta="center">
                    トラックが登録されていません
                  </Text>
                </Table.Td>
              </Table.Tr>
            )}
          </Table.Tbody>
        </ScrollableTable>
      </Paper>
    </div>
  )
}
