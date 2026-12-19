import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { HandlingBadge, Pagination, ScreenPermissions } from '../../types'
import { Anchor, Badge, Button, Checkbox, Group, Paper, Table, Text, Title } from '@mantine/core'
import { CheckCheck } from 'lucide-react'
import HandlingBadges from '../../components/HandlingBadges'

export type ShipmentSummary = {
  id: number
  order_number: string
  order_numbers_label: string
  slip_number: string | null
  delivery_type_label: string
  handling_badges: HandlingBadge[]
  total_quantity: number
  recipient_name: string
  delivery_date: string | null
  carrier_label: string
  inspected_count: number
  total_count: number
  ready: boolean
  returned: boolean
  tracking_url: string | null
  truck_label: string | null
  visit_order: number | null
}

// 配送種別＋取扱いバッジのセル（出庫待ち・出荷済みの両テーブルで共用）
function DeliveryTypeCell({ shipment }: { shipment: ShipmentSummary }) {
  return (
    <Table.Td>
      <Group gap={4}>
        {shipment.delivery_type_label}
        <HandlingBadges badges={shipment.handling_badges} />
      </Group>
    </Table.Td>
  )
}

// 出庫待ち（引当済み）のテーブルと一括出庫ボタン
function WaitingShipments({
  permissions,
  waiting,
  selectedIds,
  allSelected,
  isSelectable,
  onToggle,
  onToggleAll,
  onBulkShip,
}: {
  permissions: ScreenPermissions
  waiting: ShipmentSummary[]
  selectedIds: number[]
  allSelected: boolean
  isSelectable: (o: ShipmentSummary) => boolean
  onToggle: (id: number) => void
  onToggleAll: () => void
  onBulkShip: () => void
}) {
  return (
    <>
      <Title order={4} mb="sm">
        出庫待ち（引当済み）
      </Title>
      {waiting.length === 0 ? (
        <Text c="dimmed" mb="xl">
          出庫待ちの注文はありません。
        </Text>
      ) : (
        <>
          <Group justify="flex-end" mb="sm">
            {permissions.update && (
              <Button
                size="xs"
                leftSection={<CheckCheck size={15} />}
                disabled={selectedIds.length === 0}
                onClick={onBulkShip}
              >
                選択した{selectedIds.length}件を一括出庫
              </Button>
            )}
          </Group>
          <Paper withBorder radius="md" mb="xl" style={{ overflow: 'hidden' }}>
            <ScrollableTable striped highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th w={36}>
                    <Checkbox
                      aria-label="検品完了の箱をすべて選択"
                      checked={allSelected}
                      onChange={onToggleAll}
                    />
                  </Table.Th>
                  <Table.Th>注文番号</Table.Th>
                  <Table.Th>伝票番号</Table.Th>
                  <Table.Th>配送種別</Table.Th>
                  <Table.Th>個数</Table.Th>
                  <Table.Th>出荷先</Table.Th>
                  <Table.Th>配送予定日</Table.Th>
                  <Table.Th>検品</Table.Th>
                  <Table.Th></Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {waiting.map((o) => (
                  <Table.Tr key={o.id}>
                    <Table.Td>
                      {isSelectable(o) && (
                        <Checkbox
                          aria-label={`${o.slip_number} を選択`}
                          checked={selectedIds.includes(o.id)}
                          onChange={() => onToggle(o.id)}
                        />
                      )}
                    </Table.Td>
                    <Table.Td>{o.order_numbers_label}</Table.Td>
                    <Table.Td>{o.slip_number}</Table.Td>
                    <DeliveryTypeCell shipment={o} />
                    <Table.Td>{o.total_quantity}</Table.Td>
                    <Table.Td>{o.recipient_name}</Table.Td>
                    <Table.Td>{o.delivery_date}</Table.Td>
                    <Table.Td>
                      {o.inspected_count} / {o.total_count} 件
                      {o.ready && (
                        <Badge color="teal" variant="light" ml="sm">
                          検品完了
                        </Badge>
                      )}
                    </Table.Td>
                    <Table.Td>
                      <Button component={Link} href={`/shipment_boxes/${o.id}/shipment`} size="xs">
                        出庫登録
                      </Button>
                    </Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </ScrollableTable>
          </Paper>
        </>
      )}
    </>
  )
}

// 出荷済み・返品済みのテーブル（追跡リンク・返品登録）
function ShippedShipments({
  permissions,
  shipped,
  recentShippedLimit,
}: {
  permissions: ScreenPermissions
  shipped: ShipmentSummary[]
  recentShippedLimit: number
}) {
  return (
    <>
      <Title order={4} mb="sm">
        {`出荷済み・返品済み（最近${recentShippedLimit}件）`}
      </Title>
      {permissions.update && (
        <Group justify="flex-end" mb="sm">
          <Button component={Link} href="/truck_dispatches" size="xs">
            配車最適化
          </Button>
        </Group>
      )}
      <Text size="sm" c="dimmed" mb="sm">
        「配送状況を確認」は、伝票番号で配送業者の問い合わせページを検索するリンクです。
      </Text>
      {shipped.length === 0 ? (
        <Text c="dimmed">出荷済みの注文はまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>伝票番号</Table.Th>
                <Table.Th>配送種別</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>出荷先</Table.Th>
                <Table.Th>業者</Table.Th>
                <Table.Th>配車</Table.Th>
                <Table.Th>追跡</Table.Th>
                <Table.Th>返品</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {shipped.map((o) => (
                <Table.Tr key={o.id}>
                  <Table.Td>{o.order_numbers_label}</Table.Td>
                  <Table.Td>{o.slip_number}</Table.Td>
                  <DeliveryTypeCell shipment={o} />
                  <Table.Td>{o.total_quantity}</Table.Td>
                  <Table.Td>{o.recipient_name}</Table.Td>
                  <Table.Td>{o.carrier_label}</Table.Td>
                  <Table.Td>
                    {o.truck_label ? `${o.truck_label} / 訪問 ${o.visit_order}` : '未配車'}
                  </Table.Td>
                  <Table.Td>
                    {o.tracking_url && (
                      <Anchor href={o.tracking_url} target="_blank" rel="noreferrer" size="sm">
                        配送状況を確認
                      </Anchor>
                    )}
                  </Table.Td>
                  <Table.Td>
                    {o.returned ? (
                      <Badge color="red" variant="light">
                        返品済
                      </Badge>
                    ) : (
                      <Button
                        component={Link}
                        href={`/shipment_boxes/${o.id}/return/new`}
                        size="xs"
                        variant="subtle"
                      >
                        返品登録
                      </Button>
                    )}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function ShipmentsIndexView({
  permissions,
  waiting,
  shipped,
  recentShippedLimit,
  selectedIds,
  allSelected,
  isSelectable,
  onToggle,
  onToggleAll,
  onBulkShip,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  waiting: ShipmentSummary[]
  shipped: ShipmentSummary[]
  recentShippedLimit: number
  selectedIds: number[]
  allSelected: boolean
  isSelectable: (o: ShipmentSummary) => boolean
  onToggle: (id: number) => void
  onToggleAll: () => void
  onBulkShip: () => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">出庫登録</PageTitle>

      <WaitingShipments
        permissions={permissions}
        waiting={waiting}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={onToggle}
        onToggleAll={onToggleAll}
        onBulkShip={onBulkShip}
      />

      <Pager pagination={pagination} onPageChange={onPageChange} />

      <ShippedShipments
        permissions={permissions}
        shipped={shipped}
        recentShippedLimit={recentShippedLimit}
      />
    </div>
  )
}
