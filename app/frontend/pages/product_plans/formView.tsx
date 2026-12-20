import { NativeSelect, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'

export type ProductPlanFormData = {
  code: string
  name: string
  artist_id: number | string
  sales_unit_id: number | string
  sales_type: string
  ticket_issuance_method: string
  sales_start_on: string
  sales_end_on: string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function ProductPlanFormView({
  data,
  errors,
  processing,
  artists,
  salesUnits,
  salesTypes,
  ticketIssuanceMethods,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: ProductPlanFormData
  errors: Partial<Record<keyof ProductPlanFormData, string | string[]>>
  processing: boolean
  artists: LabeledOption[]
  salesUnits: { id: number; label: string; product_plan_code: string }[]
  salesTypes: ValueOption[]
  ticketIssuanceMethods: ValueOption[]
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
          readOnly={codeReadOnly || data.sales_type === 'ticket'}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <NativeSelect
          label="販売区分"
          value={data.sales_type}
          onChange={(e) => onFieldChange('sales_type', e.target.value)}
          data={salesTypes}
          error={errText(errors.sales_type)}
        />
        {data.sales_type === 'ticket' && (
          <>
            <NativeSelect
              label="販売単位"
              value={String(data.sales_unit_id)}
              onChange={(e) => onFieldChange('sales_unit_id', e.target.value)}
              data={[
                { value: '', label: '選択してください' },
                ...salesUnits.map((unit) => ({ value: String(unit.id), label: unit.label })),
              ]}
              error={errText(errors.sales_unit_id)}
            />
            <NativeSelect
              label="アーティスト"
              value={String(data.artist_id)}
              onChange={(e) => onFieldChange('artist_id', e.target.value)}
              data={selectOptions(artists, '選択してください')}
              error={errText(errors.artist_id)}
            />
            <NativeSelect
              label="発券方式"
              value={data.ticket_issuance_method}
              onChange={(e) => onFieldChange('ticket_issuance_method', e.target.value)}
              data={[{ value: '', label: '選択してください' }, ...ticketIssuanceMethods]}
              error={errText(errors.ticket_issuance_method)}
            />
          </>
        )}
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
