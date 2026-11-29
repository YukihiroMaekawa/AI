import { Head, Link, router } from '@inertiajs/react'
import { Alert, Button, Group, Paper, Table, Text, Title } from '@mantine/core'
import { AlertCircle } from 'lucide-react'

type OrderInfo = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string
  status: string
  status_label: string
}

type Row = {
  location_label: string
  shelf_label: string
  stock_quantity: number
  allocated_quantity: number
  available_quantity: number
  take: number
}

export default function OrderAllocation({
  order,
  mode,
  rows,
  required,
  total_available,
  sufficient,
}: {
  order: OrderInfo
  mode: 'preview' | 'allocated'
  rows: Row[]
  required?: number
  total_available?: number
  sufficient?: boolean
}) {
  const allocate = () => {
    if (window.confirm('この内訳で引当を確定しますか？')) {
      router.post(`/orders/${order.id}/allocation`)
    }
  }

  const release = () => {
    if (window.confirm('引当を取り消しますか？在庫は元の状態に戻ります。')) {
      router.delete(`/orders/${order.id}/allocation`)
    }
  }

  return (
    <div>
      <Head title="在庫引当" />
      <Title order={2} mb="lg">
        在庫引当
      </Title>

      <Paper withBorder radius="md" p="md" mb="lg">
        <Text mb={4}>
          注文番号: <Text span fw={600}>{order.order_number}</Text>（{order.status_label}）
        </Text>
        <Text mb={4}>
          商品: {order.product_label} / 個数: {order.quantity}
        </Text>
        <Text>
          出荷先: {order.recipient_name} / 配送予定日: {order.delivery_date}
        </Text>
      </Paper>

      {mode === 'preview' && !sufficient && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="lg">
          在庫が不足しています。必要数 {required} に対して、引当可能数は {total_available} です。
        </Alert>
      )}

      <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
        <Table striped highlightOnHover>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>ロケーション</Table.Th>
              <Table.Th>棚</Table.Th>
              <Table.Th>在庫数</Table.Th>
              <Table.Th>引当済み数</Table.Th>
              <Table.Th>引当可能数</Table.Th>
              <Table.Th>{mode === 'allocated' ? '引当数' : '今回の引当数'}</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {rows.map((row, i) => (
              <Table.Tr key={i}>
                <Table.Td>{row.location_label}</Table.Td>
                <Table.Td>{row.shelf_label}</Table.Td>
                <Table.Td>{row.stock_quantity}</Table.Td>
                <Table.Td>{row.allocated_quantity}</Table.Td>
                <Table.Td>{row.available_quantity}</Table.Td>
                <Table.Td fw={600}>{row.take}</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </Table>
      </Paper>

      <Group>
        {mode === 'preview' ? (
          <Button onClick={allocate} disabled={!sufficient}>
            引当を確定する
          </Button>
        ) : (
          <Button onClick={release} color="red">
            引当を取り消す
          </Button>
        )}
        <Button component={Link} href="/orders" variant="subtle" color="gray">
          注文一覧に戻る
        </Button>
      </Group>
    </div>
  )
}
