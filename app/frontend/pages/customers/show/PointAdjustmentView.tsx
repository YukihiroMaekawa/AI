import {
  Alert,
  Button,
  Card,
  Group,
  NumberInput,
  SegmentedControl,
  Stack,
  Table,
  Text,
  TextInput,
} from '@mantine/core'
import { Link } from '@inertiajs/react'
import { TriangleAlert } from 'lucide-react'
import PageTitle from '../../../components/PageTitle'
import type { PendingPointAdjustmentRequest, PointAdjustmentForm } from './types'

// ポイントの手動増減フォーム。増減の可否判定はサーバー側で行い、
// ここは入力と送信ボタンだけを持つ
export default function PointAdjustmentView({
  adjustment,
  pendingRequests,
  error,
  processing,
  onChange,
  onSubmit,
}: {
  adjustment: PointAdjustmentForm
  pendingRequests: PendingPointAdjustmentRequest[]
  error?: string
  processing: boolean
  onChange: (field: keyof PointAdjustmentForm, value: string) => void
  onSubmit: () => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <PageTitle mb="md">ポイントの手動増減</PageTitle>
      <Stack gap="md">
        {pendingRequests.length > 0 && (
          <div>
            <Text fw={600} mb="xs">
              申請中
            </Text>
            <Table>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>内容</Table.Th>
                  <Table.Th>申請者</Table.Th>
                  <Table.Th>承認者</Table.Th>
                  <Table.Th>申請日時</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {pendingRequests.map((request) => (
                  <Table.Tr key={request.id}>
                    <Table.Td>
                      <Link href={`/point_adjustment_requests/${request.id}`}>
                        {request.direction_label} {request.points}pt
                      </Link>
                    </Table.Td>
                    <Table.Td>{request.requester_name}</Table.Td>
                    <Table.Td>{request.approver_name}</Table.Td>
                    <Table.Td>{request.created_at}</Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </Table>
          </div>
        )}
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
            申請内容へ進む
          </Button>
        </Group>
      </Stack>
    </Card>
  )
}
