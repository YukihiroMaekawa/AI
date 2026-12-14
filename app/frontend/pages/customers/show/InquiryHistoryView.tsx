import { Link } from '@inertiajs/react'
import { Badge, Button, Card, Group, Stack, Text } from '@mantine/core'
import PageTitle from '../../../components/PageTitle'
import { StatusBadge } from '../../../components/ui'
import InquiryChat from '../../../components/InquiryChat'
import { formatDateTime, formatNumber } from '../../../lib/format'
import type { CustomerDetail } from './types'

// 問い合わせ履歴（直近分）。やり取りはチャット形式で表示し、
// 件名から問い合わせ詳細へ移動できる
export default function InquiryHistoryView({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <Group justify="space-between" mb="md">
        <PageTitle>問い合わせ履歴</PageTitle>
        <Text size="sm" c="dimmed">
          全{formatNumber(customer.inquiries_total_count)}件中 直近{customer.inquiries.length}件
        </Text>
      </Group>
      {customer.inquiries.length === 0 ? (
        <Text c="dimmed" mb="lg">
          問い合わせ履歴はまだありません
        </Text>
      ) : (
        <Stack gap="md" mb="lg">
          {customer.inquiries.map((inquiry) => (
            <Card key={inquiry.id} withBorder radius="lg" padding="lg">
              <Group gap="sm" mb="xs">
                <Button
                  component={Link}
                  href={`/inquiries/${inquiry.id}`}
                  size="sm"
                  variant="subtle"
                  px={0}
                  fw={700}
                >
                  {inquiry.subject}
                </Button>
                <StatusBadge status={inquiry.status} label={inquiry.status_label} />
                <Badge variant="light" color="gray">
                  {inquiry.category_label}
                </Badge>
              </Group>
              <Text size="sm" c="dimmed" mb="md">
                関連注文: {inquiry.order_number || '-'} / 受付日時:{' '}
                {formatDateTime(inquiry.received_at)} / 最終更新日時:{' '}
                {formatDateTime(inquiry.updated_at)}
              </Text>
              <InquiryChat messages={inquiry.messages} />
            </Card>
          ))}
        </Stack>
      )}
    </>
  )
}
