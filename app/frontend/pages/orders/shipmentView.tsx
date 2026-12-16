import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Alert, Button, Group, Paper, Table, Text } from '@mantine/core'
import { AlertCircle, Truck } from 'lucide-react'

type ShipmentLine = {
  product_label: string
  location_label: string
  shelf_label: string
  quantity: number
  stock_before: number
  stock_after: number
  inspected: boolean
}

export type ShipmentData = {
  id: number
  order_id: number
  order_number: string
  order_numbers_label: string
  slip_number: string | null
  delivery_type_label: string
  total_quantity: number
  recipient_name: string
  delivery_date: string | null
  inspected_count: number
  total_count: number
  ready: boolean
  lines: ShipmentLine[]
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ShipmentView({
  shipment,
  baseError,
  onShip,
}: {
  shipment: ShipmentData
  baseError?: string
  onShip: () => void
}) {
  return (
    <div>
      <PageTitle mb="xs">出庫登録</PageTitle>
      <Text c="dimmed" mb="lg">
        注文番号: {shipment.order_numbers_label} / 伝票番号: {shipment.slip_number} / 出荷先:{' '}
        {shipment.recipient_name} / 配送予定日: {shipment.delivery_date}
      </Text>

      {baseError && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="lg">
          {baseError}
        </Alert>
      )}

      {!shipment.ready && (
        <Alert color="yellow" icon={<AlertCircle size={16} />} mb="lg">
          検品が完了していません（{shipment.inspected_count} / {shipment.total_count} 件）。先に
          <Link href={`/shipment_boxes/${shipment.id}/inspection`} className="mx-1 underline">
            検品
          </Link>
          を完了してください。
        </Alert>
      )}

      <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
        <ScrollableTable striped highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>SKU</Table.Th>
              <Table.Th>ロケーション</Table.Th>
              <Table.Th>棚</Table.Th>
              <Table.Th>出庫数</Table.Th>
              <Table.Th>在庫（出庫前 → 出庫後）</Table.Th>
              <Table.Th>検品</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {shipment.lines.map((line, i) => (
              <Table.Tr key={i}>
                <Table.Td>{line.product_label}</Table.Td>
                <Table.Td>{line.location_label}</Table.Td>
                <Table.Td>{line.shelf_label}</Table.Td>
                <Table.Td>{line.quantity}</Table.Td>
                <Table.Td>
                  {line.stock_before} → {line.stock_after}
                </Table.Td>
                <Table.Td>{line.inspected ? '検品済み' : '未検品'}</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      </Paper>

      <Group>
        <Button onClick={onShip} disabled={!shipment.ready} leftSection={<Truck size={16} />}>
          出庫を確定する
        </Button>
        <Button component={Link} href="/shipments" variant="subtle" color="gray">
          出庫登録一覧に戻る
        </Button>
      </Group>
    </div>
  )
}
