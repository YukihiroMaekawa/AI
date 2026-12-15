import { Alert, Badge, Button, Group, Paper, Stack, Table, Text } from '@mantine/core'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { AlertCircle } from 'lucide-react'
import Pager from '../../components/Pager'
import { formatDateTime } from '../../lib/format'
import type { Pagination, ScreenPermissions } from '../../types'

export type ShipmentReturn = {
  id: number
  slip_number: string
  order_number: string
  order_numbers_label: string
  delivery_type_label: string
  total_quantity: number
  reason_label: string
  returned_at: string
  restocked_at: string | null
  restockable: boolean
  cancellable: boolean
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
// （在庫戻し・取消の可否判定はサーバー側が持ち、ここはフラグどおりに表示するだけ）
export default function ShipmentReturnsIndexView({
  permissions,
  shipmentReturns,
  pagination,
  baseError,
  onRestock,
  onCancel,
  onPageChange,
}: {
  permissions: ScreenPermissions
  shipmentReturns: ShipmentReturn[]
  pagination: Pagination
  baseError?: string
  onRestock: (record: ShipmentReturn) => void
  onCancel: (record: ShipmentReturn) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">返品履歴</PageTitle>

      {baseError && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="lg">
          {baseError}
        </Alert>
      )}

      {shipmentReturns.length === 0 ? (
        <Text c="dimmed">返品の履歴はまだありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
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
                  <Table.Td>{formatDateTime(record.returned_at)}</Table.Td>
                  <Table.Td>{record.slip_number}</Table.Td>
                  <Table.Td>{record.order_numbers_label}</Table.Td>
                  <Table.Td>{record.delivery_type_label}</Table.Td>
                  <Table.Td>{record.total_quantity}</Table.Td>
                  <Table.Td>{record.reason_label}</Table.Td>
                  <Table.Td>
                    <Stack gap={4} align="flex-start">
                      <Badge color="red" variant="light">
                        返品済
                      </Badge>
                      {record.restocked_at && (
                        <>
                          <Badge color="teal" variant="light">
                            在庫戻し済
                          </Badge>
                          <Text size="xs" c="dimmed">
                            {formatDateTime(record.restocked_at)}
                          </Text>
                        </>
                      )}
                    </Stack>
                  </Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      {record.restockable && permissions.update && (
                        <Button size="xs" variant="subtle" onClick={() => onRestock(record)}>
                          在庫戻し
                        </Button>
                      )}
                      {record.cancellable && permissions.destroy && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onCancel(record)}
                        >
                          取消
                        </Button>
                      )}
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
