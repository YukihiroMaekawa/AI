import { Group, Paper, Stack, Table, Text } from '@mantine/core'
import { formatNumber } from '../../../lib/format'
import type { OrderAmounts } from './types'

// 金額の内訳表示（単価は注文時点のスナップショット。計算はサーバー側で済んでいる）
export default function OrderAmountsSummaryView({ amounts }: { amounts: OrderAmounts }) {
  if (amounts.total_amount === null) {
    return (
      <Paper withBorder radius="md" p="sm">
        <Text size="sm" c="dimmed">
          金額: 未設定（販売金額が未設定の販売用商品CDを含むため、金額を計算できません）
        </Text>
      </Paper>
    )
  }
  return (
    <Paper withBorder radius="md" p="sm">
      <Text fw={700} mb="xs">
        金額
      </Text>
      <Table verticalSpacing="xs">
        <Table.Thead>
          <Table.Tr>
            <Table.Th>販売用商品CD</Table.Th>
            <Table.Th>個数</Table.Th>
            <Table.Th>単価（税抜）</Table.Th>
            <Table.Th>税率</Table.Th>
            <Table.Th>金額（税抜）</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {amounts.lines.map((line, index) => (
            <Table.Tr key={index}>
              <Table.Td>{line.product_label}</Table.Td>
              <Table.Td>{line.quantity}</Table.Td>
              <Table.Td>{formatNumber(line.unit_price)}円</Table.Td>
              <Table.Td>{line.tax_rate}%</Table.Td>
              <Table.Td>{formatNumber(line.amount)}円</Table.Td>
              <Table.Td>
                {line.coupon_code
                  ? `${line.coupon_code}（−${formatNumber(line.coupon_discount_amount)}円）`
                  : '−'}
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
      <Stack gap={2} mt="sm">
        <Group justify="space-between">
          <Text size="sm">小計（税抜）</Text>
          <Text size="sm">{formatNumber(amounts.subtotal)}円</Text>
        </Group>
        {amounts.tax_breakdown.map((row) => (
          <Group justify="space-between" key={row.tax_rate}>
            <Text size="sm">
              消費税（{row.tax_rate}%対象 {formatNumber(row.taxable_amount)}円）
            </Text>
            <Text size="sm">{formatNumber(row.tax_amount)}円</Text>
          </Group>
        ))}
        {amounts.discount_total !== null && amounts.discount_total > 0 && (
          <Group justify="space-between">
            <Text size="sm">クーポン割引</Text>
            <Text size="sm">−{formatNumber(amounts.discount_total)}円</Text>
          </Group>
        )}
        {amounts.point_discount_amount !== null && amounts.point_discount_amount > 0 && (
          <Group justify="space-between">
            <Text size="sm">ポイント割引</Text>
            <Text size="sm">−{formatNumber(amounts.point_discount_amount)}円</Text>
          </Group>
        )}
        <Group justify="space-between">
          <Text fw={700}>合計（税込）</Text>
          <Text fw={700}>{formatNumber(amounts.total_amount)}円</Text>
        </Group>
      </Stack>
    </Paper>
  )
}
