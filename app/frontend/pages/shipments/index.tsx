import { Head, Link } from '@inertiajs/react'
import { Badge, Button, Group, Paper, Table, Text, Title } from '@mantine/core'

type Summary = {
  id: number
  order_number: string
  slip_number: string | null
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  carrier_label: string
  inspected_count: number
  total_count: number
  ready: boolean
}

export default function ShipmentsIndex({
  waiting,
  shipped,
}: {
  waiting: Summary[]
  shipped: Summary[]
}) {
  return (
    <div>
      <Head title="出庫登録" />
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
                <Table.Th>商品</Table.Th>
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
                  <Table.Td>{o.product_label}</Table.Td>
                  <Table.Td>{o.quantity}</Table.Td>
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
                    <Button component={Link} href={`/orders/${o.id}/shipment`} size="xs">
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
      {shipped.length === 0 ? (
        <Text c="dimmed">出荷済みの注文はまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>伝票番号</Table.Th>
                <Table.Th>商品</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>出荷先</Table.Th>
                <Table.Th>業者</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {shipped.map((o) => (
                <Table.Tr key={o.id}>
                  <Table.Td>{o.order_number}</Table.Td>
                  <Table.Td>{o.slip_number}</Table.Td>
                  <Table.Td>{o.product_label}</Table.Td>
                  <Table.Td>{o.quantity}</Table.Td>
                  <Table.Td>{o.recipient_name}</Table.Td>
                  <Table.Td>{o.carrier_label}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}
      <Group mt="md" />
    </div>
  )
}
