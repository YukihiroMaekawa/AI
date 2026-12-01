import { Paper, Stack, Textarea, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import { errText } from '../../lib/format'

export type SupplierFormData = { code: string; name: string; address: string }

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function SupplierFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: SupplierFormData
  errors: Partial<Record<keyof SupplierFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof SupplierFormData, value: string) => void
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
          label="仕入先コード"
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
        <Textarea
          label="住所"
          rows={2}
          value={data.address}
          onChange={(e) => onFieldChange('address', e.target.value)}
          error={errText(errors.address)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/suppliers" />
      </Stack>
    </Paper>
  )
}
