import { Link } from '@inertiajs/react'
import {
  Button,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { DateInput } from '@mantine/dates'
import { Plus, Trash2 } from 'lucide-react'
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

        <div>
          <Text size="sm" fw={500} mb="xs">
            入庫予定明細（商品×個数）
          </Text>
          <Stack gap="xs">
            {data.lines.map((line, index) => (
              <Group key={index} align="flex-end" wrap="nowrap">
                <NativeSelect
                  label={index === 0 ? '商品' : undefined}
                  value={line.product_id}
                  onChange={(e) => onLineChange(index, 'product_id', e.target.value)}
                  data={[
                    { value: '', label: '選択してください' },
                    ...products.map((p) => ({ value: String(p.id), label: p.label })),
                  ]}
                  style={{ flex: 1 }}
                />
                <NumberInput
                  label={index === 0 ? '個数' : undefined}
                  min={1}
                  step={1}
                  value={line.quantity}
                  onChange={(value) => onLineChange(index, 'quantity', Number(value))}
                  w={110}
                />
                <Button
                  variant="subtle"
                  color="red"
                  px="xs"
                  disabled={data.lines.length <= 1}
                  onClick={() => onRemoveLine(index)}
                  aria-label="明細を削除"
                >
                  <Trash2 size={16} />
                </Button>
              </Group>
            ))}
          </Stack>
          <Button
            variant="light"
            size="xs"
            mt="xs"
            leftSection={<Plus size={14} />}
            onClick={onAddLine}
          >
            明細を追加
          </Button>
          {errText(errors.inbound_schedule_lines) && (
            <Text size="sm" c="red" mt="xs">
              {errText(errors.inbound_schedule_lines)}
            </Text>
          )}
        </div>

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
