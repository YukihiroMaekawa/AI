import { Paper, Stack, Table, Text, Title } from '@mantine/core'
import { formatNumber } from '../../../lib/format'

export type CardPaymentHistory = {
  id: number
  kind_label: string
  status_label: string
  amount: number
  message: string | null
  created_at: string
}

export type OrderPayment = {
  payment_method_label: string
  amount: number
  received_at: string
}

// クレカのやり取り履歴（1円与信・取り消し・決済）と入金データの表示。
// 入金データは入金済みのみで、未入金の間は表示しない
export default function CardPaymentHistoryView({
  histories,
  orderPayment,
}: {
  histories: CardPaymentHistory[]
  orderPayment: OrderPayment | null
}) {
  if (histories.length === 0 && !orderPayment) return null

  return (
    <Paper withBorder radius="md" p="md" mt="md" maw={720}>
      <Stack gap="sm">
        <Title order={4}>カード決済履歴・入金</Title>
        {orderPayment && (
          <Text size="sm">
            入金済み: {formatNumber(orderPayment.amount)}円（
            {orderPayment.payment_method_label} / {orderPayment.received_at}）
          </Text>
        )}
        {histories.length > 0 && (
          <Table striped verticalSpacing="xs">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>日時</Table.Th>
                <Table.Th>操作</Table.Th>
                <Table.Th>金額</Table.Th>
                <Table.Th>結果</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {histories.map((history) => (
                <Table.Tr key={history.id}>
                  <Table.Td>{history.created_at}</Table.Td>
                  <Table.Td>{history.kind_label}</Table.Td>
                  <Table.Td>{formatNumber(history.amount)}円</Table.Td>
                  <Table.Td>
                    {history.status_label}
                    {history.message && (
                      <Text size="xs" c="dimmed">
                        {history.message}
                      </Text>
                    )}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        )}
      </Stack>
    </Paper>
  )
}
