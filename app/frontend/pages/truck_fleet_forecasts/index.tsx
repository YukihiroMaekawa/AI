import { Head, router, usePage } from '@inertiajs/react'
import { Alert, Badge, Button, Group, SegmentedControl, Stack, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { ScrollableTable } from '../../components/ui'
import type { SharedProps, ValueOption } from '../../types'

type FleetRow = {
  area_id?: number
  area_name?: string
  warehouse_id: number
  warehouse_label: string | null
  forecast_orders?: number
  boxes_by_size: Record<string, number>
  daily_load: number
  required_trucks: number | null
  active_trucks: number
  shortage: number | null
  surplus: number | null
}

type TransferProposal = {
  truck_id: number
  vehicle_number: string
  from_warehouse_id: number
  from_warehouse_label: string
  to_warehouse_id: number
  to_warehouse_label: string
}

export default function TruckFleetForecastsIndex({
  period_days,
  period_options,
  history_from,
  history_to,
  areas,
  warehouses,
  transfers,
}: {
  period_days: number
  period_options: ValueOption<number>[]
  history_from: string
  history_to: string
  areas: FleetRow[]
  warehouses: FleetRow[]
  transfers: TransferProposal[]
}) {
  const { auth } = usePage<SharedProps>().props
  const canTransfer = auth?.permissions.truck_fleet_forecasts?.update ?? false

  const changePeriod = (value: string) => {
    router.get('/truck_fleet_forecast', { period_days: value }, { preserveScroll: true })
  }

  const transferTruck = (proposal: TransferProposal) => {
    if (
      !window.confirm(
        `${proposal.vehicle_number}を${proposal.from_warehouse_label}から${proposal.to_warehouse_label}へ移動しますか？`,
      )
    ) {
      return
    }

    router.post('/truck_fleet_forecast/transfer', {
      truck_id: proposal.truck_id,
      target_warehouse_id: proposal.to_warehouse_id,
      period_days,
    })
  }

  return (
    <>
      <Head title="トラック過不足予測" />
      <Group justify="space-between" mb="xs">
        <PageTitle>トラック過不足予測</PageTitle>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        直近28日（{history_from}〜{history_to}
        ）の需要予測を配送エリアと倉庫に配分し、期間中の1日平均負荷から必要台数を算出します。
      </Text>

      <Group mb="md">
        <Text size="sm">予測期間</Text>
        <SegmentedControl
          value={String(period_days)}
          onChange={changePeriod}
          data={period_options.map((option) => ({
            value: String(option.value),
            label: option.label,
          }))}
        />
      </Group>

      {warehouses.some((row) => row.required_trucks === null) && (
        <Alert color="yellow" mb="md">
          トラックが未登録のため、積載量を基準とした必要台数は算出できません。
        </Alert>
      )}

      <Stack gap="lg">
        <section>
          <Text fw={600} mb="xs">
            倉庫ごとの過不足
          </Text>
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>倉庫</Table.Th>
                <Table.Th>予測箱数（サイズ別）</Table.Th>
                <Table.Th>1日平均積載</Table.Th>
                <Table.Th>必要台数</Table.Th>
                <Table.Th>稼働台数</Table.Th>
                <Table.Th>過不足</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {warehouses.map((row) => (
                <Table.Tr key={row.warehouse_id}>
                  <Table.Td>{row.warehouse_label}</Table.Td>
                  <Table.Td>{formatBoxes(row.boxes_by_size)}</Table.Td>
                  <Table.Td>{row.daily_load}</Table.Td>
                  <Table.Td>{formatCount(row.required_trucks)}</Table.Td>
                  <Table.Td>{row.active_trucks}</Table.Td>
                  <Table.Td>{renderBalance(row.shortage, row.surplus)}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </section>

        <section>
          <Text fw={600} mb="xs">
            エリアごとの需要
          </Text>
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>エリア</Table.Th>
                <Table.Th>倉庫</Table.Th>
                <Table.Th>予測注文件数</Table.Th>
                <Table.Th>予測箱数（サイズ別）</Table.Th>
                <Table.Th>必要台数</Table.Th>
                <Table.Th>稼働台数</Table.Th>
                <Table.Th>不足台数</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {areas.map((row) => (
                <Table.Tr key={`${row.area_id}-${row.warehouse_id}`}>
                  <Table.Td>{row.area_name}</Table.Td>
                  <Table.Td>{row.warehouse_label || '未割当'}</Table.Td>
                  <Table.Td>{row.forecast_orders}</Table.Td>
                  <Table.Td>{formatBoxes(row.boxes_by_size)}</Table.Td>
                  <Table.Td>{formatCount(row.required_trucks)}</Table.Td>
                  <Table.Td>{row.active_trucks}</Table.Td>
                  <Table.Td>{renderBalance(row.shortage, 0)}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </section>

        <section>
          <Text fw={600} mb="xs">
            所属倉庫の変更提案
          </Text>
          {transfers.length === 0 ? (
            <Text c="dimmed" size="sm">
              現在、移動できるトラックの提案はありません。
            </Text>
          ) : (
            <ScrollableTable highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>トラック</Table.Th>
                  <Table.Th>移動元</Table.Th>
                  <Table.Th>移動先</Table.Th>
                  {canTransfer && <Table.Th>操作</Table.Th>}
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {transfers.map((proposal) => (
                  <Table.Tr key={proposal.truck_id}>
                    <Table.Td>{proposal.vehicle_number}</Table.Td>
                    <Table.Td>{proposal.from_warehouse_label}</Table.Td>
                    <Table.Td>{proposal.to_warehouse_label}</Table.Td>
                    {canTransfer && (
                      <Table.Td>
                        <Button variant="light" onClick={() => transferTruck(proposal)}>
                          所属倉庫を変更
                        </Button>
                      </Table.Td>
                    )}
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </ScrollableTable>
          )}
        </section>
      </Stack>
    </>
  )
}

function formatBoxes(boxes: Record<string, number>) {
  const rows = Object.entries(boxes)
    .filter(([, count]) => count > 0)
    .sort(([left], [right]) => Number(right) - Number(left))
  return rows.length ? rows.map(([size, count]) => `${size}区分 ${count}箱`).join(' / ') : '—'
}

function formatCount(count: number | null) {
  return count === null ? '算出不可' : `${count}台`
}

function renderBalance(shortage: number | null, surplus: number | null) {
  if (shortage === null || surplus === null) return <Badge color="gray">算出不可</Badge>
  if (shortage > 0) return <Badge color="red">不足 {shortage}台</Badge>
  if (surplus > 0) return <Badge color="teal">余剰 {surplus}台</Badge>
  return <Badge color="gray">過不足なし</Badge>
}
