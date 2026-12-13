import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Stack, Textarea, TextInput } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import FormPaper from '../../components/FormPaper'
import LineItemsEditor from '../../components/LineItemsEditor'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type OrderLineForm = { product_id: number | string; quantity: number }

export type OrderFormData = {
  order_number: string
  customer_id: number | string
  used_points: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status: string
  carrier: string
  lines: OrderLineForm[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function OrderFormView({
  data,
  errors,
  processing,
  products,
  customers,
  statuses,
  carriers,
  submitLabel,
  numberReadOnly,
  customerReadOnly,
  onFieldChange,
  onLineChange,
  onAddLine,
  onRemoveLine,
  onSubmit,
}: {
  data: OrderFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  products: LabeledOption[]
  customers: LabeledOption[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
  submitLabel: string
  numberReadOnly?: boolean
  customerReadOnly?: boolean
  onFieldChange: (field: string, value: string | number) => void
  onLineChange: (index: number, field: keyof OrderLineForm, value: string | number) => void
  onAddLine: () => void
  onRemoveLine: (index: number) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={720}>
      <Stack>
        <TextInput
          label="注文番号"
          value={data.order_number}
          readOnly={numberReadOnly}
          onChange={(e) => onFieldChange('order_number', e.target.value)}
          error={errText(errors.order_number)}
        />

        <NativeSelect
          label="顧客"
          description={
            customerReadOnly ? '顧客と使用ポイントは注文登録後に変更できません' : undefined
          }
          value={String(data.customer_id ?? '')}
          disabled={customerReadOnly}
          onChange={(e) => onFieldChange('customer_id', e.target.value)}
          data={selectOptions(customers, '選択してください')}
          error={errText(errors.customer_id ?? errors.customer)}
        />
        <NumberInput
          label="使用ポイント"
          description="注文登録時に顧客のポイント残高から引きます"
          value={data.used_points}
          min={0}
          allowDecimal={false}
          disabled={customerReadOnly}
          onChange={(value) => onFieldChange('used_points', typeof value === 'number' ? value : 0)}
          error={errText(errors.used_points)}
        />

        <LineItemsEditor
          title="注文明細（商品×個数）"
          lines={data.lines}
          products={products}
          errorText={errText(errors.order_lines)}
          onLineChange={onLineChange}
          onAddLine={onAddLine}
          onRemoveLine={onRemoveLine}
        />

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
    </FormPaper>
  )
}
