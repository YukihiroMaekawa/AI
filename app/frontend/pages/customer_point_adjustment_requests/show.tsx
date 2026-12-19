import { Head, Link, router, useForm } from '@inertiajs/react'
import { Alert, Badge, Button, Card, Group, Stack, Text, Textarea } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { confirmAction } from '../../lib/confirm'
import { formatDateTime } from '../../lib/format'
import { usePageErrors } from '../../lib/usePageErrors'
import type { PointAdjustmentRequest } from './types'

export default function PointAdjustmentRequestShow({
  request,
}: {
  request: PointAdjustmentRequest
}) {
  const form = useForm({ decision_reason: '' })
  const errors = usePageErrors()
  const approve = () => {
    confirmAction('このポイント増減申請を承認しますか？', () =>
      router.post(`/point_adjustment_requests/${request.id}/approve`),
    )
  }
  const reject = () => {
    form.transform((data) => ({ point_adjustment_request: data }))
    confirmAction('このポイント増減申請を却下しますか？', () =>
      form.post(`/point_adjustment_requests/${request.id}/reject`),
    )
  }

  return (
    <>
      <Head title={`ポイント増減申請 #${request.id}`} />
      <Group justify="space-between" mb="lg">
        <Group>
          <PageTitle>ポイント増減申請 #{request.id}</PageTitle>
          <Badge color={request.status_color}>{request.status_label}</Badge>
        </Group>
        <Button component={Link} href="/point_adjustment_requests" variant="default">
          申請一覧へ戻る
        </Button>
      </Group>
      {errors.base && (
        <Alert color="red" mb="md">
          {errors.base}
        </Alert>
      )}
      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="sm">
          <Text>
            顧客:{' '}
            <Link href={`/customers/${request.customer_id}`}>
              {request.customer_code} {request.customer_name}
            </Link>
          </Text>
          <Text>
            増減: {request.direction_label} {request.points}pt
          </Text>
          <Text>理由: {request.reason || 'なし'}</Text>
          <Text>申請者: {request.requester_name}</Text>
          <Text>承認者: {request.approver_name}</Text>
          <Text>申請日時: {formatDateTime(request.created_at)}</Text>
          {request.decided_at && <Text>処理日時: {formatDateTime(request.decided_at)}</Text>}
          {request.decision_reason && <Text>却下理由: {request.decision_reason}</Text>}
        </Stack>
      </Card>
      {request.can_decide && (
        <Card withBorder radius="lg" padding="lg">
          <Stack gap="md">
            <Textarea
              label="却下理由"
              description="任意。申請者に理由を残せます"
              value={form.data.decision_reason}
              maxLength={255}
              onChange={(event) => form.setData('decision_reason', event.currentTarget.value)}
              error={form.errors.decision_reason}
            />
            <Group justify="flex-end">
              <Button color="red" variant="light" onClick={reject} loading={form.processing}>
                却下
              </Button>
              <Button onClick={approve}>承認してポイントを反映</Button>
            </Group>
          </Stack>
        </Card>
      )}
    </>
  )
}
