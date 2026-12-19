import { Head, Link, useForm } from '@inertiajs/react'
import {
  Alert,
  Button,
  Card,
  Group,
  NativeSelect,
  NumberInput,
  SegmentedControl,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import PageTitle from '../../../components/PageTitle'
import { usePageErrors } from '../../../lib/usePageErrors'

type Adjustment = {
  direction: 'increase' | 'decrease'
  points: string
  reason: string
}

type Approver = { value: string; label: string; email: string }

export default function NewPointAdjustmentRequest({
  customer,
  adjustment,
  approvers,
}: {
  customer: { id: number; code: string; name: string }
  adjustment: Adjustment
  approvers: Approver[]
}) {
  const form = useForm({
    ...adjustment,
    approver_id: '',
  })
  const errors = usePageErrors()

  const submit = () => {
    form.transform((data) => ({ point_adjustment: data }))
    form.post(`/customers/${customer.id}/point_adjustment`)
  }

  return (
    <>
      <Head title="ポイント増減申請" />
      <Group justify="space-between" mb="lg">
        <PageTitle>ポイント増減申請</PageTitle>
        <Button component={Link} href={`/customers/${customer.id}`} variant="default">
          顧客詳細へ戻る
        </Button>
      </Group>
      <Card withBorder radius="lg" padding="lg">
        <Stack gap="md">
          <Text>
            顧客: {customer.code} {customer.name}
          </Text>
          {(errors.base || errors.points || errors.direction) && (
            <Alert color="red">{errors.base || errors.points || errors.direction}</Alert>
          )}
          <Group align="flex-end">
            <Stack gap={4}>
              <Text size="sm" fw={500}>
                増減
              </Text>
              <SegmentedControl
                value={form.data.direction}
                onChange={(value) => form.setData('direction', value as Adjustment['direction'])}
                data={[
                  { value: 'increase', label: '増やす' },
                  { value: 'decrease', label: '減らす' },
                ]}
              />
            </Stack>
            <NumberInput
              label="ポイント数"
              description="1以上の整数"
              value={form.data.points}
              min={1}
              allowDecimal={false}
              onChange={(value) => form.setData('points', String(value))}
              error={form.errors.points}
            />
          </Group>
          <TextInput
            label="理由"
            description="任意。255文字以内"
            value={form.data.reason}
            maxLength={255}
            onChange={(event) => form.setData('reason', event.currentTarget.value)}
            error={form.errors.reason}
          />
          <NativeSelect
            label="承認者"
            data={[
              { value: '', label: '承認者をユーザー名で選択' },
              ...approvers.map(({ value, label, email }) => ({
                value,
                label: `${label}（${email}）`,
              })),
            ]}
            value={form.data.approver_id}
            onChange={(event) => form.setData('approver_id', event.currentTarget.value)}
            error={errors.approver || errors.approver_id}
            required
          />
          <Group justify="flex-end">
            <Button loading={form.processing} onClick={submit}>
              申請する
            </Button>
          </Group>
        </Stack>
      </Card>
    </>
  )
}
