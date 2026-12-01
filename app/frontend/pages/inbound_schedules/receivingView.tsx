import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Stack, Table, Text, Title } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import { StatusBadge } from '../../components/ui'
import type { LabeledOption } from '../../types'

export type ReceivingScheduleInfo = {
  id: number
  schedule_number: string
  supplier_label: string
  warehouse_label: string
  scheduled_date: string
  status: string
  status_label: string
}

export type ReceivingLine = {
  id: number
  product_label: string
  quantity: number
  shelf_id: number | null
  shelf_label: string | null
  expiry_date: string | null
  received_at: string | null
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ReceivingView({
  schedule,
  mode,
  lines,
  shelfOptions,
  selections,
  expiries,
  allSelected,
  onSelect,
  onExpiryChange,
  onReceive,
  onCancel,
}: {
  schedule: ReceivingScheduleInfo
  mode: 'pending' | 'received'
  lines: ReceivingLine[]
  shelfOptions: LabeledOption[]
  selections: Record<number, string>
  expiries: Record<number, string>
  allSelected: boolean
  onSelect: (lineId: number, shelfId: string) => void
  onExpiryChange: (lineId: number, value: string) => void
  onReceive: () => void
  onCancel: () => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        {mode === 'pending' ? '入庫確定' : '入庫取消'}
      </Title>

      <Paper withBorder radius="md" p="md" mb="lg">
        <Text mb={4}>
          入庫予定番号:{' '}
          <Text span fw={600}>
            {schedule.schedule_number}
          </Text>{' '}
          <StatusBadge status={schedule.status} label={schedule.status_label} />
        </Text>
        <Stack gap={2}>
          <Text>仕入先: {schedule.supplier_label}</Text>
          <Text>入庫先倉庫: {schedule.warehouse_label}</Text>
          <Text>入庫予定日: {schedule.scheduled_date}</Text>
        </Stack>
      </Paper>

      <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
        <Table striped highlightOnHover verticalSpacing="sm">
          <Table.Thead>
            <Table.Tr>
              <Table.Th>商品</Table.Th>
              <Table.Th>予定数量</Table.Th>
              <Table.Th>入庫先の棚</Table.Th>
              <Table.Th>賞味期限</Table.Th>
              {mode === 'received' && <Table.Th>入庫日時</Table.Th>}
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {lines.map((line) => (
              <Table.Tr key={line.id}>
                <Table.Td>{line.product_label}</Table.Td>
                <Table.Td>{line.quantity}</Table.Td>
                <Table.Td>
                  {mode === 'pending' ? (
                    <NativeSelect
                      aria-label={`入庫先の棚（${line.product_label}）`}
                      value={selections[line.id] ?? ''}
                      onChange={(e) => onSelect(line.id, e.target.value)}
                      data={[
                        { value: '', label: '選択してください' },
                        ...shelfOptions.map((s) => ({ value: String(s.id), label: s.label })),
                      ]}
                    />
                  ) : (
                    line.shelf_label
                  )}
                </Table.Td>
                <Table.Td>
                  {mode === 'pending' ? (
                    <DateInput
                      aria-label={`賞味期限（${line.product_label}）`}
                      valueFormat="YYYY-MM-DD"
                      value={expiries[line.id] || null}
                      onChange={(value) => onExpiryChange(line.id, value ?? '')}
                      clearable
                    />
                  ) : (
                    (line.expiry_date ?? 'なし')
                  )}
                </Table.Td>
                {mode === 'received' && <Table.Td>{line.received_at}</Table.Td>}
              </Table.Tr>
            ))}
          </Table.Tbody>
        </Table>
      </Paper>

      <Group>
        {mode === 'pending' ? (
          <Button onClick={onReceive} disabled={!allSelected}>
            入庫を確定する
          </Button>
        ) : (
          <Button onClick={onCancel} color="red">
            入庫を取り消す
          </Button>
        )}
        <Button component={Link} href="/inbound_schedules" variant="subtle" color="gray">
          入庫予定一覧に戻る
        </Button>
      </Group>
    </div>
  )
}
