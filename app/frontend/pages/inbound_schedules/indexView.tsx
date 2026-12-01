import { Link } from '@inertiajs/react'
import {
  Badge,
  Button,
  Group,
  NativeSelect,
  Paper,
  Table,
  Text,
  TextInput,
  Title,
} from '@mantine/core'
import { Download, Plus, Upload } from 'lucide-react'
import { StatusBadge } from '../../components/ui'
import Pager, { Pagination } from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { LabeledOption } from '../../types'

export type InboundSchedule = {
  id: number
  schedule_number: string
  product_label: string
  lines: { product_label: string; quantity: number }[]
  quantity: number
  supplier_label: string
  supplier_name: string
  warehouse_label: string
  scheduled_date: string
  status: string
  status_label: string
  editable: boolean
  overdue: boolean
  days_overdue: number | null
  receiving_label: string
}

export type InboundScheduleFilters = {
  schedule_number: string
  supplier_id: string
  warehouse_id: string
  product_id: string
  status: string
  scheduled_from: string
  scheduled_to: string
}

export type { Pagination }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function InboundSchedulesIndexView({
  schedules,
  pagination,
  suppliers,
  warehouses,
  products,
  statuses,
  form,
  exportHref,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  schedules: InboundSchedule[]
  pagination: Pagination
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: LabeledOption[]
  statuses: { value: string; label: string }[]
  form: InboundScheduleFilters
  exportHref: string
  onFormChange: (form: InboundScheduleFilters) => void
  onSearch: () => void
  onDelete: (schedule: InboundSchedule) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Title order={2}>入庫予定一覧</Title>
        <Group gap="sm">
          <Button
            component={Link}
            href="/inbound_schedules/import"
            variant="default"
            leftSection={<Upload size={16} />}
          >
            CSV取り込み
          </Button>
          <Button
            component="a"
            href={exportHref}
            variant="default"
            leftSection={<Download size={16} />}
          >
            CSVダウンロード
          </Button>
          <Button component={Link} href="/inbound_schedules/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        </Group>
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="入庫予定番号"
          value={form.schedule_number}
          onChange={(e) => onFormChange({ ...form, schedule_number: e.target.value })}
        />
        <NativeSelect
          label="仕入先"
          value={form.supplier_id}
          onChange={(e) => onFormChange({ ...form, supplier_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...suppliers.map((s) => ({ value: String(s.id), label: s.label })),
          ]}
        />
        <NativeSelect
          label="倉庫"
          value={form.warehouse_id}
          onChange={(e) => onFormChange({ ...form, warehouse_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...warehouses.map((w) => ({ value: String(w.id), label: w.label })),
          ]}
        />
        <NativeSelect
          label="商品"
          value={form.product_id}
          onChange={(e) => onFormChange({ ...form, product_id: e.target.value })}
          data={[
            { value: '', label: 'すべて' },
            ...products.map((p) => ({ value: String(p.id), label: p.label })),
          ]}
        />
        <NativeSelect
          label="ステータス"
          value={form.status}
          onChange={(e) => onFormChange({ ...form, status: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...statuses]}
        />
        <TextInput
          label="入庫予定日（から）"
          type="date"
          value={form.scheduled_from}
          onChange={(e) => onFormChange({ ...form, scheduled_from: e.target.value })}
        />
        <TextInput
          label="入庫予定日（まで）"
          type="date"
          value={form.scheduled_to}
          onChange={(e) => onFormChange({ ...form, scheduled_to: e.target.value })}
        />
      </SearchPanel>

      {schedules.length === 0 ? (
        <Text c="dimmed">該当する入庫予定がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>入庫予定番号</Table.Th>
                <Table.Th>仕入先</Table.Th>
                <Table.Th>倉庫</Table.Th>
                <Table.Th>商品</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>入庫予定日</Table.Th>
                <Table.Th>ステータス</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {schedules.map((schedule) => (
                <Table.Tr key={schedule.id}>
                  <Table.Td>{schedule.schedule_number}</Table.Td>
                  <Table.Td>{schedule.supplier_name}</Table.Td>
                  <Table.Td>{schedule.warehouse_label}</Table.Td>
                  <Table.Td>
                    {schedule.lines.map((line, i) => (
                      <Text key={i} size="sm">
                        {line.product_label}
                      </Text>
                    ))}
                  </Table.Td>
                  <Table.Td>
                    {schedule.lines.map((line, i) => (
                      <Text key={i} size="sm">
                        {line.quantity}
                      </Text>
                    ))}
                  </Table.Td>
                  <Table.Td>
                    {schedule.scheduled_date}
                    {schedule.overdue && (
                      <Badge color="red" variant="light" radius="sm" ml={6}>
                        遅延 {schedule.days_overdue} 日
                      </Badge>
                    )}
                  </Table.Td>
                  <Table.Td>
                    <StatusBadge status={schedule.status} label={schedule.status_label} />
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {/* 入庫確定／入庫取消は共通の画面へ進む（ラベルはサーバー側が決める） */}
                      <Button
                        component={Link}
                        href={`/inbound_schedules/${schedule.id}/receiving`}
                        size="xs"
                        variant="subtle"
                      >
                        {schedule.receiving_label}
                      </Button>
                      {/* 編集・削除はサーバー側が判定した editable のものだけ表示する */}
                      {schedule.editable && (
                        <>
                          <Button
                            component={Link}
                            href={`/inbound_schedules/${schedule.id}/edit`}
                            size="xs"
                            variant="subtle"
                          >
                            編集
                          </Button>
                          <Button
                            size="xs"
                            variant="subtle"
                            color="red"
                            onClick={() => onDelete(schedule)}
                          >
                            削除
                          </Button>
                        </>
                      )}
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
