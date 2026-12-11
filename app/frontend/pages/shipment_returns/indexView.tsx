import { Badge, Button, Paper, Table, Text, Title } from '@mantine/core'
import Pager, { Pagination } from '../../components/Pager'

export type ShipmentReturn = {
  id: number
  slip_number: string
  order_number: string
  delivery_type_label: string
  total_quantity: number
  reason_label: string
  returned_at: string
}

export type { Pagination }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ShipmentReturnsIndexView({
  shipmentReturns,
  pagination,
  onCancel,
  onPageChange,
}: {
  shipmentReturns: ShipmentReturn[]
  pagination: Pagination
  onCancel: (record: ShipmentReturn) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        返品履歴
      </Title>

      {shipmentReturns.length === 0 ? (
        <Text c="dimmed">返品の履歴はまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>登録日時</Table.Th>
                <Table.Th>伝票番号</Table.Th>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>配送種別</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>返品理由</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {shipmentReturns.map((record) => (
                <Table.Tr key={record.id}>
                  <Table.Td>{new Date(record.returned_at).toLocaleString('ja-JP')}</Table.Td>
                  <Table.Td>{record.slip_number}</Table.Td>
                  <Table.Td>{record.order_number}</Table.Td>
                  <Table.Td>{record.delivery_type_label}</Table.Td>
                  <Table.Td>{record.total_quantity}</Table.Td>
                  <Table.Td>{record.reason_label}</Table.Td>
                  <Table.Td>
                    <Badge color="red" variant="light">
                      返品済
                    </Badge>
                  </Table.Td>
                  <Table.Td>
                    <Button size="xs" variant="subtle" color="red" onClick={() => onCancel(record)}>
                      取消
                    </Button>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
