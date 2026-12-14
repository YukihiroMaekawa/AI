import {
  Alert,
  Button,
  Card,
  Group,
  NumberInput,
  SegmentedControl,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { TriangleAlert } from 'lucide-react'
import PageTitle from '../../../components/PageTitle'
import type { PointAdjustmentForm } from './types'

// ポイントの手動増減フォーム。増減の可否判定はサーバー側で行い、
// ここは入力と送信ボタンだけを持つ
export default function PointAdjustmentView({
  adjustment,
  error,
  processing,
  onChange,
  onSubmit,
}: {
  adjustment: PointAdjustmentForm
  error?: string
  processing: boolean
  onChange: (field: keyof PointAdjustmentForm, value: string) => void
  onSubmit: () => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <PageTitle mb="md">ポイントの手動増減</PageTitle>
      <Stack gap="md">
        {error && (
          <Alert color="red" icon={<TriangleAlert size={18} />}>
            {error}
          </Alert>
        )}
        <Group align="flex-end" gap="md">
          <Stack gap={4}>
            <Text size="sm" fw={500}>
              増減
            </Text>
            <SegmentedControl
              value={adjustment.direction}
              onChange={(value) => onChange('direction', value)}
              data={[
                { value: 'increase', label: '増やす' },
                { value: 'decrease', label: '減らす' },
              ]}
            />
          </Stack>
          <NumberInput
            label="ポイント数"
            description="1以上の整数"
            value={adjustment.points}
            min={1}
            allowDecimal={false}
            onChange={(value) => onChange('points', String(value))}
          />
          <TextInput
            label="理由"
            description="任意。ポイント履歴に残ります"
            value={adjustment.reason}
            onChange={(e) => onChange('reason', e.target.value)}
            style={{ flex: 1, minWidth: 200 }}
          />
          <Button onClick={onSubmit} loading={processing}>
            調整する
          </Button>
        </Group>
      </Stack>
    </Card>
  )
}
