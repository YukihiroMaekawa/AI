import type { ReactNode } from 'react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Link } from '@inertiajs/react'
import { Badge, Button, Code, Group, Paper, Stack, Table, Text, Title } from '@mantine/core'
import type { StatusInfo } from '../../types'

export type WebhookDetail = {
  id: number
  name: string
  url: string
  enabled: boolean
  events: string[]
  secret: string
  events_with_labels: { name: string; label: string }[]
}

export type DeliveryAttempt = {
  attempt_number: number
  response_code: number | null
  error_message: string | null
  succeeded: boolean
  attempted_at: string | null
}

export type WebhookDelivery = {
  id: number
  event: string
  event_label: string
  subject_label: string | null
  resendable: boolean
  attempts_count: number
  last_response_code: number | null
  last_error: string | null
  last_attempted_at: string | null
  created_at: string | null
  attempts: DeliveryAttempt[]
} & StatusInfo

const STATUS_COLORS: Record<string, string> = {
  pending: 'yellow',
  succeeded: 'green',
  failed: 'red',
}

// 詳細カードの1行（項目名＋値）
function DetailRow({
  label,
  align,
  children,
}: {
  label: string
  align?: 'flex-start'
  children: ReactNode
}) {
  return (
    <Group align={align}>
      <Text fw={600} w={120}>
        {label}
      </Text>
      {children}
    </Group>
  )
}

// Webhookの設定内容（名前・URL・状態・対象イベント・シークレット）
function WebhookDetailCard({
  webhook,
  onRegenerateSecret,
}: {
  webhook: WebhookDetail
  onRegenerateSecret: () => void
}) {
  return (
    <Paper withBorder radius="md" p="lg" mb="lg" maw={720}>
      <Stack gap="sm">
        <DetailRow label="名前">
          <Text>{webhook.name}</Text>
        </DetailRow>
        <DetailRow label="URL">
          <Text>{webhook.url}</Text>
        </DetailRow>
        <DetailRow label="状態">
          <Badge color={webhook.enabled ? 'green' : 'gray'}>
            {webhook.enabled ? '有効' : '無効'}
          </Badge>
        </DetailRow>
        <DetailRow label="対象イベント" align="flex-start">
          <Stack gap={2}>
            {webhook.events_with_labels.length === 0 ? (
              <Text c="dimmed">なし</Text>
            ) : (
              webhook.events_with_labels.map((event) => (
                <Text key={event.name} size="sm">
                  {event.label}（{event.name}）
                </Text>
              ))
            )}
          </Stack>
        </DetailRow>
        <DetailRow label="シークレット" align="flex-start">
          <Stack gap="xs">
            <Code>{webhook.secret}</Code>
            <div>
              <Button size="xs" variant="subtle" onClick={onRegenerateSecret}>
                シークレットを再発行
              </Button>
            </div>
          </Stack>
        </DetailRow>
      </Stack>
    </Paper>
  )
}

// 送信履歴のテーブル（試行ごとの結果を含む。失敗した送信は再送できる）
function DeliveryHistory({
  deliveries,
  pendingDeliveriesCount,
  onResend,
}: {
  deliveries: WebhookDelivery[]
  pendingDeliveriesCount: number
  onResend: (deliveryId: number) => void
}) {
  return (
    <>
      <Title order={3} mb="md">
        送信履歴
      </Title>
      <Text size="sm" mb="sm">
        送信待ち: {pendingDeliveriesCount}件
      </Text>
      {deliveries.length === 0 ? (
        <Text c="dimmed">送信履歴はまだありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>発生日時</Table.Th>
                <Table.Th>イベント</Table.Th>
                <Table.Th>対象</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>試行</Table.Th>
                <Table.Th>最終試行</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {deliveries.map((delivery) => (
                <Table.Tr key={delivery.id}>
                  <Table.Td>{delivery.created_at}</Table.Td>
                  <Table.Td>
                    {delivery.event_label}
                    <Text size="xs" c="dimmed">
                      {delivery.event}
                    </Text>
                  </Table.Td>
                  <Table.Td>{delivery.subject_label}</Table.Td>
                  <Table.Td>
                    <Badge color={STATUS_COLORS[delivery.status] ?? 'gray'}>
                      {delivery.status_label}
                    </Badge>
                    {delivery.last_error && (
                      <Text size="xs" c="red">
                        {delivery.last_error}
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>
                    {delivery.attempts_count}回
                    {delivery.attempts.length > 0 && (
                      <Stack gap={0}>
                        {delivery.attempts.map((attempt) => (
                          <Text key={attempt.attempt_number} size="xs" c="dimmed">
                            {attempt.attempt_number}回目:{' '}
                            {attempt.succeeded
                              ? `成功（${attempt.response_code}）`
                              : `失敗 ${attempt.error_message ?? ''}`}
                          </Text>
                        ))}
                      </Stack>
                    )}
                  </Table.Td>
                  <Table.Td>{delivery.last_attempted_at ?? '-'}</Table.Td>
                  <Table.Td>
                    {delivery.resendable && (
                      <Button size="xs" variant="subtle" onClick={() => onResend(delivery.id)}>
                        再送
                      </Button>
                    )}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function WebhookShowView({
  webhook,
  pendingDeliveriesCount,
  deliveries,
  onRegenerateSecret,
  onDelete,
  onResend,
}: {
  webhook: WebhookDetail
  pendingDeliveriesCount: number
  deliveries: WebhookDelivery[]
  onRegenerateSecret: () => void
  onDelete: () => void
  onResend: (deliveryId: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>Webhook詳細</PageTitle>
        <Group gap="xs">
          <Button component={Link} href={`/webhooks/${webhook.id}/edit`} variant="subtle">
            編集
          </Button>
          <Button variant="subtle" color="red" onClick={onDelete}>
            削除
          </Button>
          <Button component={Link} href="/webhooks" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Group>

      <WebhookDetailCard webhook={webhook} onRegenerateSecret={onRegenerateSecret} />

      <DeliveryHistory
        deliveries={deliveries}
        pendingDeliveriesCount={pendingDeliveriesCount}
        onResend={onResend}
      />
    </div>
  )
}
