import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Stack, TextInput } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import LineItemsEditor from '../../components/LineItemsEditor'
import { errText } from '../../lib/format'
import type { LabeledOption } from '../../types'

export type InboundScheduleLineForm = { product_id: number | string; quantity: number }

export type InboundScheduleFormData = {
  schedule_number: string
  supplier_id: number | string
  warehouse_id: number | string
  scheduled_date: string
  lines: InboundScheduleLineForm[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function InboundScheduleFormView({
  data,
  errors,
  processing,
  suppliers,
  warehouses,
  products,
  submitLabel,
  numberReadOnly,
  onFieldChange,
  onLineChange,
  onAddLine,
  onRemoveLine,
  onSubmit,
}: {
  data: InboundScheduleFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: LabeledOption[]
  submitLabel: string
  numberReadOnly?: boolean
  onFieldChange: (field: string, value: string | number) => void
  onLineChange: (
    index: number,
    field: keyof InboundScheduleLineForm,
    value: string | number,
  ) => void
  onAddLine: () => void
  onRemoveLine: (index: number) => void
  onSubmit: () => void
}) {
  return (
    <Paper
      component="form"
      onSubmit={(e: React.FormEvent) => {
        e.preventDefault()
        onSubmit()
      }}
      withBorder
      radius="md"
      p="lg"
      maw={720}
    >
      <Stack>
        <TextInput
          label="入庫予定番号"
          value={data.schedule_number}
          readOnly={numberReadOnly}
          onChange={(e) => onFieldChange('schedule_number', e.target.value)}
          error={errText(errors.schedule_number)}
        />
        <NativeSelect
          label="仕入先"
          value={data.supplier_id}
          onChange={(e) => onFieldChange('supplier_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...suppliers.map((s) => ({ value: String(s.id), label: s.label })),
          ]}
          error={errText(errors.supplier_id)}
        />
        <NativeSelect
          label="倉庫"
          value={data.warehouse_id}
          onChange={(e) => onFieldChange('warehouse_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...warehouses.map((w) => ({ value: String(w.id), label: w.label })),
          ]}
          error={errText(errors.warehouse_id)}
        />

        <LineItemsEditor
          title="入庫予定明細（商品×個数）"
          lines={data.lines}
          products={products}
          errorText={errText(errors.inbound_schedule_lines)}
          onLineChange={onLineChange}
          onAddLine={onAddLine}
          onRemoveLine={onRemoveLine}
        />

        <DateInput
          label="入庫予定日"
          valueFormat="YYYY-MM-DD"
          value={data.scheduled_date || null}
          onChange={(value) => onFieldChange('scheduled_date', value ?? '')}
          error={errText(errors.scheduled_date)}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/inbound_schedules" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
