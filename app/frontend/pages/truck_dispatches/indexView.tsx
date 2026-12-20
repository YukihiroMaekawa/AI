import { Link } from '@inertiajs/react'
import {
  ActionIcon,
  Button,
  Group,
  Paper,
  Select,
  Stack,
  Text,
  TextInput,
  Title,
} from '@mantine/core'
import { ArrowDown, ArrowUp } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import RouteMap from './RouteMap'

export type DispatchBox = {
  id: number
  slip_number: string
  packaging_size: number | null
  order_numbers_label: string
}

export type DispatchStop = {
  id: number
  warehouse_id: number
  warehouse_label: string
  truck_id: number | null
  visit_order: number | null
  recipient_name: string
  address: string
  locality: string
  boxes: DispatchBox[]
  load: number
  dispatchable: boolean
}

export type DispatchTruck = {
  id: number
  label: string
  vehicle_number: string
  warehouse_id: number
  warehouse_label: string
  capacity: number
  last_visit_order: number
  load: number
}

export default function TruckDispatchesIndexView({
  deliveryDate,
  departureTime,
  availableDates,
  stops,
  trucks,
  canUpdate,
  onDateChange,
  onDepartureTimeChange,
  onTruckChange,
  onMove,
  onConfirm,
  onRecalculate,
}: {
  deliveryDate: string | null
  departureTime: string
  availableDates: string[]
  stops: DispatchStop[]
  trucks: DispatchTruck[]
  canUpdate: boolean
  onDateChange: (date: string | null) => void
  onDepartureTimeChange: (time: string) => void
  onTruckChange: (stopId: number, truckId: number | null) => void
  onMove: (stopId: number, direction: -1 | 1) => void
  onConfirm: () => void
  onRecalculate: () => void
}) {
  const assignedStops = stops.filter((stop) => stop.truck_id !== null)
  const unassignedStops = stops.filter((stop) => stop.truck_id === null)
  const tourTrucks = trucks.filter((truck) =>
    assignedStops.some((stop) => stop.truck_id === truck.id),
  )

  return (
    <Stack>
      <Group justify="space-between" align="flex-end">
        <PageTitle>配車最適化</PageTitle>
        <Group>
          {canUpdate && deliveryDate && (
            <Button variant="default" size="sm" onClick={onRecalculate}>
              到着時間帯を再計算
            </Button>
          )}
          <Button component={Link} href="/shipments" variant="default" size="sm">
            出庫登録へ戻る
          </Button>
        </Group>
      </Group>

      <Paper withBorder p="md" radius="md">
        <Group align="flex-end" justify="space-between">
          <div>
            <Title order={4} mb="xs">
              配送予定日
            </Title>
            <Select
              aria-label="配送予定日"
              placeholder="出庫済みの箱はありません"
              data={availableDates}
              value={deliveryDate}
              onChange={onDateChange}
              w={220}
            />
          </div>
          <TextInput
            aria-label="出発時刻"
            label="出発時刻"
            type="time"
            value={departureTime}
            onChange={(event) => onDepartureTimeChange(event.currentTarget.value)}
            w={140}
          />
          <Text size="sm" c="dimmed" maw={560}>
            未配車の出庫済み箱を、倉庫・配送先・梱包サイズ区分ごとにまとめます。
            住所の位置情報を使わないため、訪問順図は市区町村単位の近さによる模式表示です。
          </Text>
        </Group>
      </Paper>

      {deliveryDate && stops.length === 0 && (
        <Text c="dimmed">この配送予定日の未配車箱はありません。</Text>
      )}

      {tourTrucks.map((truck) => {
        const routeStops = assignedStops
          .filter((stop) => stop.truck_id === truck.id)
          .sort((left, right) => (left.visit_order ?? 0) - (right.visit_order ?? 0))
        return (
          <Paper key={truck.id} withBorder p="md" radius="md">
            <Stack>
              <Group justify="space-between">
                <Title order={4}>
                  {truck.label} · {truck.warehouse_label}
                </Title>
                <Text size="sm">
                  提案時積載量 {truck.load} / {truck.capacity}
                </Text>
              </Group>
              <Text size="xs" c="dimmed">
                訪問順の模式図（実際の地図上の位置ではありません）
              </Text>
              <RouteMap truckLabel={truck.label} stops={routeStops} />
              {routeStops.map((stop) => (
                <DispatchStopCard
                  key={stop.id}
                  stop={stop}
                  trucks={trucks.filter((option) => option.warehouse_id === stop.warehouse_id)}
                  canUpdate={canUpdate}
                  onTruckChange={onTruckChange}
                  onMove={onMove}
                />
              ))}
            </Stack>
          </Paper>
        )
      })}

      {unassignedStops.length > 0 && (
        <Paper withBorder p="md" radius="md">
          <Stack>
            <Title order={4}>未割り当て（積載余力のあるトラックがありません）</Title>
            {unassignedStops.map((stop) => (
              <DispatchStopCard
                key={stop.id}
                stop={stop}
                trucks={trucks.filter((option) => option.warehouse_id === stop.warehouse_id)}
                canUpdate={canUpdate}
                onTruckChange={onTruckChange}
                onMove={onMove}
              />
            ))}
          </Stack>
        </Paper>
      )}

      {canUpdate && stops.length > 0 && (
        <Group justify="flex-end">
          <Button onClick={onConfirm} disabled={assignedStops.length === 0}>
            配車を確定する（{assignedStops.reduce((count, stop) => count + stop.boxes.length, 0)}
            箱）
          </Button>
        </Group>
      )}
    </Stack>
  )
}

function DispatchStopCard({
  stop,
  trucks,
  canUpdate,
  onTruckChange,
  onMove,
}: {
  stop: DispatchStop
  trucks: DispatchTruck[]
  canUpdate: boolean
  onTruckChange: (stopId: number, truckId: number | null) => void
  onMove: (stopId: number, direction: -1 | 1) => void
}) {
  return (
    <Paper withBorder p="sm" radius="sm">
      <Group justify="space-between" align="flex-start">
        <div>
          <Text fw={600}>
            {stop.visit_order ? `訪問 ${stop.visit_order} · ` : ''}
            {stop.locality} · {stop.recipient_name}
          </Text>
          <Text size="sm">{stop.address}</Text>
          <Text size="xs" c="dimmed">
            {stop.boxes
              .map((box) => `${box.slip_number}（${box.packaging_size ?? 'サイズ不明'}）`)
              .join('、')}
          </Text>
        </div>
        <Group align="flex-end" gap="xs">
          {canUpdate ? (
            <>
              <Select
                aria-label={`${stop.recipient_name}の割当トラック`}
                placeholder="トラックを選択"
                clearable
                disabled={!stop.dispatchable}
                data={trucks.map((truck) => ({ value: String(truck.id), label: truck.label }))}
                value={stop.truck_id === null ? null : String(stop.truck_id)}
                onChange={(value) => onTruckChange(stop.id, value ? Number(value) : null)}
                w={190}
              />
              {!stop.dispatchable && (
                <Text size="xs" c="red">
                  梱包サイズ区分を判定できません
                </Text>
              )}
              {stop.truck_id !== null && (
                <Group gap={2}>
                  <ActionIcon
                    aria-label={`${stop.recipient_name}を前へ`}
                    variant="default"
                    onClick={() => onMove(stop.id, -1)}
                  >
                    <ArrowUp size={15} />
                  </ActionIcon>
                  <ActionIcon
                    aria-label={`${stop.recipient_name}を後ろへ`}
                    variant="default"
                    onClick={() => onMove(stop.id, 1)}
                  >
                    <ArrowDown size={15} />
                  </ActionIcon>
                </Group>
              )}
            </>
          ) : (
            <Text size="sm" c="dimmed">
              {trucks.find((truck) => truck.id === stop.truck_id)?.label ?? '未割り当て'}
            </Text>
          )}
        </Group>
      </Group>
    </Paper>
  )
}
