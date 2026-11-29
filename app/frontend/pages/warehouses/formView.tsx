import { Paper, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import { errText } from '../../lib/format'

export type WarehouseFormData = { code: string; name: string }


// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function WarehouseFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: WarehouseFormData
  errors: Partial<Record<keyof WarehouseFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof WarehouseFormData, value: string) => void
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
      maw={600}
    >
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
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/warehouses" />
      </Stack>
    </Paper>
  )
}
