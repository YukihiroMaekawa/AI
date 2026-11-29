import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, Text, Textarea, TextInput } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import { Plus, Trash2 } from 'lucide-react'

export type OrderLineForm = { product_id: number | string; quantity: number }

export type OrderFormData = {
  order_number: string
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status: string
  carrier: string
  lines: OrderLineForm[]
}

export type Option = { id?: number; value?: string; label: string }

const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function OrderFormView({
  data,
  errors,
  processing,
  products,
  statuses,
  carriers,
  submitLabel,
  numberReadOnly,
  onFieldChange,
  onLineChange,
  onAddLine,
  onRemoveLine,
  onSubmit,
}: {
  data: OrderFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  products: { id: number; label: string }[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
  submitLabel: string
  numberReadOnly?: boolean
  onFieldChange: (field: string, value: string | number) => void
  onLineChange: (index: number, field: keyof OrderLineForm, value: string | number) => void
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
          label="注文番号"
          value={data.order_number}
          readOnly={numberReadOnly}
          onChange={(e) => onFieldChange('order_number', e.target.value)}
          error={errText(errors.order_number)}
        />

        <div>
          <Text size="sm" fw={500} mb="xs">
            注文明細（商品×個数）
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
          {errText(errors.order_lines) && (
            <Text size="sm" c="red" mt="xs">
              {errText(errors.order_lines)}
            </Text>
          )}
        </div>

        <TextInput
          label="出荷先名"
          value={data.recipient_name}
          onChange={(e) => onFieldChange('recipient_name', e.target.value)}
          error={errText(errors.recipient_name)}
        />
        <Textarea
          label="出荷先住所"
          rows={2}
          value={data.recipient_address}
          onChange={(e) => onFieldChange('recipient_address', e.target.value)}
          error={errText(errors.recipient_address)}
        />
        <TextInput
          label="電話番号（任意）"
          value={data.recipient_phone}
          onChange={(e) => onFieldChange('recipient_phone', e.target.value)}
          error={errText(errors.recipient_phone)}
        />
        <DateInput
          label="配送予定日"
          valueFormat="YYYY-MM-DD"
          value={data.delivery_date || null}
          onChange={(value) => onFieldChange('delivery_date', value ?? '')}
          error={errText(errors.delivery_date)}
        />
        <NativeSelect
          label="ステータス"
          value={data.status}
          onChange={(e) => onFieldChange('status', e.target.value)}
          data={statuses}
          error={errText(errors.status)}
        />
        <NativeSelect
          label="配送業者"
          value={data.carrier}
          onChange={(e) => onFieldChange('carrier', e.target.value)}
          data={carriers}
          error={errText(errors.carrier)}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/orders" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
