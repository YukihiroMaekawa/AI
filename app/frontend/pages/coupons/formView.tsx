import {
  Alert,
  Checkbox,
  MultiSelect,
  NativeSelect,
  NumberInput,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { DateInput } from '@mantine/dates'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import type { LabeledOption, ValueOption } from '../../types'

export type CouponFormData = {
  code: string
  name: string
  discount_type: string
  discount_value: number | string
  starts_on: string
  ends_on: string
  all_customers: boolean
  customer_ids: number[]
  product_variant_ids: number[]
}

type FormErrors = Partial<Record<keyof CouponFormData | 'base', string | string[]>>

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない。
// 対象顧客・期間重複などの判定はサーバー側で行い、結果はエラーとして受け取る
export default function CouponFormView({
  data,
  errors,
  processing,
  discountTypes,
  customers,
  couponVariants,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: CouponFormData
  errors: FormErrors
  processing: boolean
  discountTypes: ValueOption[]
  customers: LabeledOption[]
  couponVariants: LabeledOption[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof CouponFormData, value: string | number | boolean | number[]) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={640}>
      <Stack>
        {errText(errors.base) && (
          <Alert color="red" title="登録できませんでした">
            {errText(errors.base)}
          </Alert>
        )}
        <TextInput
          label="クーポン番号"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="名称"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <NativeSelect
          label="割引種別"
          value={data.discount_type}
          onChange={(e) => onFieldChange('discount_type', e.target.value)}
          data={discountTypes}
          error={errText(errors.discount_type)}
        />
        <NumberInput
          label="割引値（定額は円、定率は%）"
          description="割引は注文の税込合計に対して適用されます"
          min={1}
          step={1}
          value={data.discount_value === '' ? '' : Number(data.discount_value)}
          onChange={(value) => onFieldChange('discount_value', value === '' ? '' : Number(value))}
          error={errText(errors.discount_value)}
        />
        <DateInput
          label="開始日"
          valueFormat="YYYY-MM-DD"
          value={data.starts_on || null}
          onChange={(value) => onFieldChange('starts_on', value ?? '')}
          error={errText(errors.starts_on)}
        />
        <DateInput
          label="終了日（無期限の場合は空欄）"
          valueFormat="YYYY-MM-DD"
          clearable
          value={data.ends_on || null}
          onChange={(value) => onFieldChange('ends_on', value ?? '')}
          error={errText(errors.ends_on)}
        />
        <Checkbox
          label="全顧客対象"
          description="チェックしない場合は、対象顧客を選択してください"
          checked={data.all_customers}
          onChange={(e) => onFieldChange('all_customers', e.currentTarget.checked)}
        />
        <MultiSelect
          label="対象顧客"
          description="選択した顧客だけが使えます（1顧客あたり1回まで）"
          data={customers.map((customer) => ({
            value: String(customer.id),
            label: customer.label,
          }))}
          value={data.customer_ids.map(String)}
          onChange={(values) => onFieldChange('customer_ids', values.map(Number))}
          searchable
          disabled={data.all_customers}
        />
        <MultiSelect
          label="紐付けるクーポン対象（販売用商品CD）"
          description="クーポンフラグのある販売用商品CDだけ選択できます。同じ販売用商品CDには期間が重ならないクーポンを複数紐付けできます"
          data={couponVariants.map((variant) => ({
            value: String(variant.id),
            label: variant.label,
          }))}
          value={data.product_variant_ids.map(String)}
          onChange={(values) => onFieldChange('product_variant_ids', values.map(Number))}
          searchable
        />
        <Text size="xs" c="dimmed">
          注文登録時にクーポン対象の販売用商品CDを指定すると、その時点で有効なクーポンが確定して明細に記録されます
        </Text>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/coupons" />
      </Stack>
    </FormPaper>
  )
}
