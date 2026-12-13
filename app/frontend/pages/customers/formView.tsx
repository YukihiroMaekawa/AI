import { Stack, Textarea, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type CustomerFormData = {
  code: string
  name: string
  address: string
  phone: string
  email: string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function CustomerFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: CustomerFormData
  errors: Partial<Record<keyof CustomerFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof CustomerFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <TextInput
          label="顧客コード"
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
        <TextInput
          label="電話"
          value={data.phone}
          onChange={(e) => onFieldChange('phone', e.target.value)}
          error={errText(errors.phone)}
        />
        <TextInput
          label="メール"
          type="email"
          value={data.email}
          onChange={(e) => onFieldChange('email', e.target.value)}
          error={errText(errors.email)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/customers" />
      </Stack>
    </FormPaper>
  )
}
