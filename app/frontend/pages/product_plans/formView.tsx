import { Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type ProductPlanFormData = {
  code: string
  name: string
  sales_start_on: string
  sales_end_on: string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function ProductPlanFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: ProductPlanFormData
  errors: Partial<Record<keyof ProductPlanFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof ProductPlanFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <TextInput
          label="企画コード"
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
        <TextInput
          label="販売開始日"
          type="date"
          value={data.sales_start_on}
          onChange={(e) => onFieldChange('sales_start_on', e.target.value)}
          error={errText(errors.sales_start_on)}
          description="未設定なら開始日の制限なし"
        />
        <TextInput
          label="販売終了日"
          type="date"
          value={data.sales_end_on}
          onChange={(e) => onFieldChange('sales_end_on', e.target.value)}
          error={errText(errors.sales_end_on)}
          description="未設定なら終了日の制限なし。期間外の企画の商品は注文登録できません"
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/product_plans" />
      </Stack>
    </FormPaper>
  )
}
