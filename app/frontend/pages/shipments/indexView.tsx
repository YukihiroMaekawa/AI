import { Link } from '@inertiajs/react'
import { Anchor, Badge, Button, Paper, Table, Text, Title } from '@mantine/core'

export type ShipmentSummary = {
  id: number
  order_number: string
  slip_number: string | null
  delivery_type_label: string
  total_quantity: number
  recipient_name: string
  delivery_date: string | null
  carrier_label: string
  inspected_count: number
  total_count: number
  ready: boolean
  tracking_url: string | null
}

// プレゼンテーションコンポーネント: props だけで描画し、状態や通信は持たない
export default function ShipmentsIndexView({
  waiting,
  shipped,
}: {
  waiting: ShipmentSummary[]
  shipped: ShipmentSummary[]
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        出庫登録
      </Title>

      <Title order={4} mb="sm">
        出庫待ち（引当済み）
      </Title>
      {waiting.length === 0 ? (
        <Text c="dimmed" mb="xl">
          出庫待ちの注文はありません。
        </Text>
      ) : (
        <Paper withBorder radius="md" mb="xl" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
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
                  <Table.Td>{o.order_number}</Table.Td>
                  <Table.Td>{o.slip_number}</Table.Td>
                  <Table.Td>{o.delivery_type_label}</Table.Td>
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
          </Table>
        </Paper>
      )}

      <Title order={4} mb="sm">
        出荷済み（最近20件）
      </Title>
      <Text size="sm" c="dimmed" mb="sm">
        「配送状況を確認」は、伝票番号で配送業者の問い合わせページを検索するリンクです。
      </Text>
      {shipped.length === 0 ? (
        <Text c="dimmed">出荷済みの注文はまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>伝票番号</Table.Th>
                <Table.Th>配送種別</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>出荷先</Table.Th>
                <Table.Th>業者</Table.Th>
                <Table.Th>追跡</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {shipped.map((o) => (
                <Table.Tr key={o.id}>
                  <Table.Td>{o.order_number}</Table.Td>
                  <Table.Td>{o.slip_number}</Table.Td>
                  <Table.Td>{o.delivery_type_label}</Table.Td>
                  <Table.Td>{o.total_quantity}</Table.Td>
                  <Table.Td>{o.recipient_name}</Table.Td>
                  <Table.Td>{o.carrier_label}</Table.Td>
                  <Table.Td>
                    {o.tracking_url && (
                      <Anchor href={o.tracking_url} target="_blank" rel="noreferrer" size="sm">
                        配送状況を確認
                      </Anchor>
                    )}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}
    </div>
  )
}
