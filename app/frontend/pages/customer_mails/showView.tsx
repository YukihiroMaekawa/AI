import { Link } from '@inertiajs/react'
import { Button, Card, Group, Paper, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { ScrollableTable, StatusBadge } from '../../components/ui'
import { formatDateTime, formatNumber } from '../../lib/format'
import type { StatusInfo } from '../../types'

export type Delivery = {
  id: number
  customer_code: string
  customer_name: string
  email: string
  sent_at: string | null
  error_message: string | null
} & StatusInfo

export type CampaignDetail = {
  id: number
  subject: string
  body: string
  recipients_count: number
  sent_count: number
  batch_run_id: number | null
  created_at: string
  deliveries: Delivery[]
}

// プレゼンテーションコンポーネント: props だけで描画する
export default function CustomerMailsShowView({ campaign }: { campaign: CampaignDetail }) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>メール通知詳細</PageTitle>
        <Button component={Link} href="/customer_mails" variant="default">
          メール通知へ戻る
        </Button>
      </Group>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Text size="sm" c="dimmed">
          {formatDateTime(campaign.created_at)} ／ 宛先 {formatNumber(campaign.recipients_count)}件
          ／ 送信済み {formatNumber(campaign.sent_count)}件
        </Text>
        <Text fw={700} size="lg" mt="xs">
          {campaign.subject}
        </Text>
        <Text mt="sm" style={{ whiteSpace: 'pre-wrap' }}>
          {campaign.body}
        </Text>
        {campaign.batch_run_id && (
          <Button
            component={Link}
            href={`/batch_runs/${campaign.batch_run_id}`}
            size="xs"
            variant="subtle"
            mt="md"
          >
            バッチ詳細を見る
          </Button>
        )}
      </Card>

      <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
        <ScrollableTable striped highlightOnHover verticalSpacing="sm">
          <Table.Thead>
            <Table.Tr>
              <Table.Th>顧客コード</Table.Th>
              <Table.Th>名称</Table.Th>
              <Table.Th>メール</Table.Th>
              <Table.Th>ステータス</Table.Th>
              <Table.Th>送信日時</Table.Th>
              <Table.Th>エラー</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {campaign.deliveries.map((delivery) => (
              <Table.Tr key={delivery.id}>
                <Table.Td>{delivery.customer_code}</Table.Td>
                <Table.Td>{delivery.customer_name}</Table.Td>
                <Table.Td>{delivery.email}</Table.Td>
                <Table.Td>
                  <StatusBadge status={delivery.status} label={delivery.status_label} />
                </Table.Td>
                <Table.Td>{formatDateTime(delivery.sent_at)}</Table.Td>
                <Table.Td>{delivery.error_message || '-'}</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </ScrollableTable>
      </Paper>
    </div>
  )
}
