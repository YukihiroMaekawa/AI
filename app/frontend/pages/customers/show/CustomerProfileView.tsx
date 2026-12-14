import { Card, Stack, Text } from '@mantine/core'
import { formatNumber } from '../../../lib/format'
import type { CustomerDetail } from './types'

// 顧客の基本情報とポイント残高
export default function CustomerProfileView({ customer }: { customer: CustomerDetail }) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Stack gap="xs">
        <Text size="sm">住所: {customer.address || '-'}</Text>
        <Text size="sm">電話: {customer.phone || '-'}</Text>
        <Text size="sm">メール: {customer.email || '-'}</Text>
        <Text size="sm">注文件数: {formatNumber(customer.orders_count)}</Text>
        <Text size="sm">
          ランク: {customer.rank_label}（ポイント還元率{customer.point_rate_percent}%）
        </Text>
        <Text size="sm">累計購入金額: {formatNumber(customer.cumulative_purchase_amount)}円</Text>
        <Text size="lg" fw={700}>
          ポイント残高: {formatNumber(customer.point_balance)}pt
        </Text>
        {customer.expiring_soon_points > 0 && (
          <Text size="sm" c="orange">
            {`期限が近いポイント（${customer.expiring_soon_days}日以内）: `}
            {formatNumber(customer.expiring_soon_points)}pt
            {customer.nearest_point_expires_on &&
              `（最短 ${customer.nearest_point_expires_on} まで）`}
          </Text>
        )}
      </Stack>
    </Card>
  )
}
