import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Stack, Textarea, TextInput } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import FormPaper from '../../components/FormPaper'
import LineItemsEditor from '../../components/LineItemsEditor'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'
import OrderAmountsSummaryView from './form/OrderAmountsSummaryView'
import PointPreviewSummaryView from './form/PointPreviewSummaryView'
import type { OrderAmounts, OrderFormData, OrderLineForm, OrderPointPreview } from './form/types'

export type { OrderAmounts, OrderFormData, OrderLineForm, OrderPointPreview } from './form/types'

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない。
// ポイント表示は form/PointPreviewSummaryView、金額表示は
// form/OrderAmountsSummaryView、型定義は form/types に分ける
export default function OrderFormView({
  data,
  errors,
  processing,
  productVariants,
  customers,
  carriers,
  paymentMethods,
  deliveryTimeSlots,
  submitLabel,
  numberReadOnly,
  amounts,
  customerReadOnly,
  readOnly,
  pointPreview,
  pointPreviewError,
  onUseAllPoints,
  onFieldChange,
  onLineChange,
  onAddLine,
  onRemoveLine,
  onSubmit,
}: {
  data: OrderFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  productVariants: LabeledOption[]
  customers: LabeledOption[]
  carriers: ValueOption[]
  paymentMethods: ValueOption[]
  deliveryTimeSlots: ValueOption[]
  submitLabel: string
  numberReadOnly?: boolean
  amounts?: OrderAmounts
  customerReadOnly?: boolean
  readOnly?: boolean
  pointPreview?: OrderPointPreview | null
  pointPreviewError?: string | null
  onUseAllPoints?: () => void
  onFieldChange: (field: keyof OrderFormData, value: string | number) => void
  onLineChange: (index: number, field: keyof OrderLineForm, value: string | number) => void
  onAddLine: () => void
  onRemoveLine: (index: number) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={720}>
      <fieldset disabled={readOnly} style={{ border: 0, margin: 0, padding: 0 }}>
        <Stack>
          <TextInput
            label="注文番号"
            value={data.order_number}
            readOnly={numberReadOnly}
            onChange={(e) => onFieldChange('order_number', e.target.value)}
            error={errText(errors.order_number)}
          />

          {amounts && <OrderAmountsSummaryView amounts={amounts} />}
          <NativeSelect
            label="顧客"
            description={
              customerReadOnly
                ? '顧客は注文登録後に変更できません。使用ポイントは未出荷の間だけ変更できます'
                : undefined
            }
            value={String(data.customer_id ?? '')}
            disabled={customerReadOnly}
            onChange={(e) => onFieldChange('customer_id', e.target.value)}
            data={selectOptions(customers, '選択してください')}
            error={errText(errors.customer_id ?? errors.customer)}
          />
          <Group align="flex-end" wrap="nowrap">
            <NumberInput
              label="使用ポイント"
              description="1pt＝1円の割引として注文合計から引きます。使えるのは残高と注文金額（クーポン割引後）の小さい方までです"
              value={data.used_points}
              min={0}
              allowDecimal={false}
              onChange={(value) =>
                onFieldChange('used_points', typeof value === 'number' ? value : 0)
              }
              error={errText(errors.used_points)}
              style={{ flex: 1 }}
            />
            <Button
              variant="light"
              onClick={onUseAllPoints}
              disabled={
                !pointPreview ||
                pointPreview.usable_limit === null ||
                pointPreview.usable_limit <= 0
              }
            >
              全額利用
            </Button>
          </Group>
          <PointPreviewSummaryView preview={pointPreview} error={pointPreviewError} />

          <LineItemsEditor
            title="注文明細（販売用商品CD×個数）"
            lines={data.lines}
            productVariants={productVariants}
            productLabel="販売用商品CD"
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
          <Group grow>
            <NumberInput
              label="出荷先緯度（地図用・任意）"
              value={data.recipient_latitude ?? ''}
              min={-90}
              max={90}
              decimalScale={7}
              onChange={(value) => onFieldChange('recipient_latitude', value)}
              error={errText(errors.recipient_latitude)}
            />
            <NumberInput
              label="出荷先経度（地図用・任意）"
              value={data.recipient_longitude ?? ''}
              min={-180}
              max={180}
              decimalScale={7}
              onChange={(value) => onFieldChange('recipient_longitude', value)}
              error={errText(errors.recipient_longitude)}
            />
          </Group>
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
            label="配送希望時間"
            value={data.delivery_time_slot}
            onChange={(e) => onFieldChange('delivery_time_slot', e.target.value)}
            data={[{ value: '', label: '指定なし' }, ...deliveryTimeSlots]}
            error={errText(errors.delivery_time_slot)}
          />
          <TextInput
            label="ステータス"
            description="ステータスは引当・箱割り・出庫などの業務フローで変わります"
            value={data.status_label}
            readOnly
          />
          <NativeSelect
            label="配送業者"
            value={data.carrier}
            onChange={(e) => onFieldChange('carrier', e.target.value)}
            data={carriers}
            error={errText(errors.carrier)}
          />
          <NativeSelect
            label="支払い方法"
            value={data.payment_method}
            onChange={(e) => onFieldChange('payment_method', e.target.value)}
            data={[{ value: '', label: '選択してください' }, ...paymentMethods]}
            error={errText(errors.payment_method)}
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
      </fieldset>
    </FormPaper>
  )
}
