import { MultiSelect, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import type { LabeledOption } from '../../types'

export type WarehouseFormData = { code: string; name: string; area_ids: string[] }

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function WarehouseFormView({
  data,
  errors,
  areas,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onAreaIdsChange,
  onSubmit,
}: {
  data: WarehouseFormData
  errors: Partial<Record<keyof WarehouseFormData, string | string[]>>
  areas: LabeledOption[]
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof WarehouseFormData, value: string) => void
  onAreaIdsChange: (value: string[]) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <TextInput
          label="倉庫コード"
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
        <MultiSelect
          label="配送可能エリア"
          value={data.area_ids}
          data={areas.map((area) => ({ value: String(area.id), label: area.label }))}
          onChange={onAreaIdsChange}
          error={errText(errors.area_ids)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/warehouses" />
      </Stack>
    </FormPaper>
  )
}
