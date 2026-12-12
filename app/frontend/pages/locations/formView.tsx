import { NativeSelect, NumberInput, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type LocationFormData = {
  code: string
  name: string
  warehouse_id: number | string
  priority: number | string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function LocationFormView({
  data,
  errors,
  processing,
  warehouses,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: LocationFormData
  errors: Partial<Record<keyof LocationFormData, string | string[]>>
  processing: boolean
  warehouses: LabeledOption[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof LocationFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <NativeSelect
          label="倉庫"
          value={data.warehouse_id}
          onChange={(e) => onFieldChange('warehouse_id', e.target.value)}
          data={selectOptions(warehouses, '選択してください')}
          error={errText(errors.warehouse_id)}
        />
        <TextInput
          label="ロケーションコード"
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
        <NumberInput
          label="優先順位（出荷口からの近さ）"
          description="小さいほど出荷口に近いロケーションとして、ABC分析の移動提案に使います"
          value={data.priority}
          min={1}
          onChange={(value) => onFieldChange('priority', String(value))}
          error={errText(errors.priority)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/locations" />
      </Stack>
    </FormPaper>
  )
}
