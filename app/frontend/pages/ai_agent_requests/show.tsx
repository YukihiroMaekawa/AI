import { Head, Link, router, useForm } from '@inertiajs/react'
import { Alert, Badge, Button, Card, Group, Stack, Text, Textarea } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { confirmAction } from '../../lib/confirm'
import { formatDateTime } from '../../lib/format'
import type { AiAgentRequest } from './types'

const APPROVAL_COPY: Record<string, { confirmation: string; buttonLabel: string }> = {
  delivery_notice_draft: {
    confirmation: 'このAI申請を承認して配送遅延通知を顧客へ送信しますか？',
    buttonLabel: '承認して顧客へ通知',
  },
  default: {
    confirmation: 'このAI申請を承認して下書きを作成しますか？',
    buttonLabel: '承認して下書きを作成',
  },
  truck_purchase_order: {
    confirmation: 'このAI申請を承認してトラックを購入発注しますか？',
    buttonLabel: '承認してトラック購入を発注',
  },
  stock_move_application: {
    confirmation: 'このAI申請を承認して在庫を移動しますか？',
    buttonLabel: '承認して棚を移動',
  },
}

export default function AiAgentRequestShow({ request }: { request: AiAgentRequest }) {
  const form = useForm({ decision_reason: '' })
  const approvalCopy = APPROVAL_COPY[request.action_type] ?? APPROVAL_COPY.default
  const approve = () => {
    confirmAction(approvalCopy.confirmation, () =>
      router.post(`/ai_agent_requests/${request.id}/approve`),
    )
  }
  const markTruckPurchaseOrderRegistered = () => {
    confirmAction('納車されたトラックをマスターへ登録済みとして記録しますか？', () =>
      router.post(`/ai_agent_requests/${request.id}/mark_truck_purchase_order_registered`),
    )
  }
  const reject = () => {
    form.transform((data) => ({ ai_agent_request: data }))
    confirmAction('このAI申請を却下しますか？', () =>
      form.post(`/ai_agent_requests/${request.id}/reject`),
    )
  }

  return (
    <>
      <Head title={`AIエージェント申請 #${request.id}`} />
      <Group justify="space-between" mb="lg">
        <Group>
          <PageTitle>AIエージェント申請 #{request.id}</PageTitle>
          <Badge color={request.status_color}>{request.status_label}</Badge>
        </Group>
        <Button component={Link} href="/ai_agent_requests" variant="default">
          申請一覧へ戻る
        </Button>
      </Group>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="sm">
          <Text fw={600}>{request.title}</Text>
          <Text>対応案: {request.action_type_label}</Text>
          <Text>
            対象:{' '}
            {request.source_path ? (
              <Link href={request.source_path}>{request.source_label}</Link>
            ) : (
              request.source_label
            )}
          </Text>
          <Text>申請者: {request.requester_name}</Text>
          <Text>申請日時: {formatDateTime(request.created_at)}</Text>
          {request.decided_by_name && <Text>判断者: {request.decided_by_name}</Text>}
          {request.decided_at && <Text>判断日時: {formatDateTime(request.decided_at)}</Text>}
          {request.executed_at && <Text>実行日時: {formatDateTime(request.executed_at)}</Text>}
        </Stack>
      </Card>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="sm">
          <Text fw={600}>
            {request.action_type === 'delivery_notice_draft' ? '顧客への通知文' : '提案内容'}
          </Text>
          <Text style={{ whiteSpace: 'pre-wrap' }}>{request.body}</Text>
          {request.action_type === 'delivery_notice_draft' &&
            typeof request.payload.reason === 'string' && (
              <Text>申請理由: {request.payload.reason}</Text>
            )}
          {request.review_note && (
            <Text size="sm" c="dimmed">
              {request.review_note}
            </Text>
          )}
        </Stack>
      </Card>

      {request.result_message && (
        <Alert color={request.failed ? 'red' : 'teal'} mb="lg">
          {request.result_message}
          {request.result_record_path && (
            <Text mt="xs">
              {request.result_record_label}:{' '}
              <Link href={request.result_record_path}>詳細を開く</Link>
            </Text>
          )}
          {request.reply_draft && (
            <Text mt="xs" style={{ whiteSpace: 'pre-wrap' }}>
              問い合わせ返信下書き: {request.reply_draft}
            </Text>
          )}
        </Alert>
      )}
      {request.decision_reason && (
        <Alert color="gray" mb="lg">
          却下理由: {request.decision_reason}
        </Alert>
      )}

      {request.can_decide && (
        <Card withBorder radius="lg" padding="lg">
          <Stack gap="md">
            <Textarea
              label="却下理由"
              value={form.data.decision_reason}
              maxLength={255}
              onChange={(event) => form.setData('decision_reason', event.currentTarget.value)}
            />
            <Group justify="flex-end">
              <Button color="red" variant="light" onClick={reject} loading={form.processing}>
                却下
              </Button>
              <Button onClick={approve}>{approvalCopy.buttonLabel}</Button>
            </Group>
          </Stack>
        </Card>
      )}
      {request.can_mark_truck_purchase_order_registered && (
        <Card withBorder radius="lg" padding="lg" mt="lg">
          <Stack gap="md">
            <Text>
              納車後にトラックマスターへ車両を登録してから、発注を登録済みにしてください。
            </Text>
            <Group justify="flex-end">
              <Button component={Link} href="/trucks" variant="default">
                トラックマスターを開く
              </Button>
              <Button onClick={markTruckPurchaseOrderRegistered}>車両を登録済みにする</Button>
            </Group>
          </Stack>
        </Card>
      )}
    </>
  )
}
