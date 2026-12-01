import { Paper, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import { errText } from '../../lib/format'

export type DisposalReasonFormData = { code: string; name: string }

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function DisposalReasonFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: DisposalReasonFormData
  errors: Partial<Record<keyof DisposalReasonFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof DisposalReasonFormData, value: string) => void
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
          label="理由コード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
          description="コード「expired」は期限切れ理由として扱われ、廃棄上限が期限切れ数になります"
        />
        <TextInput
          label="名称"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <FormActions
          submitLabel={submitLabel}
          processing={processing}
          backHref="/disposal_reasons"
        />
      </Stack>
    </Paper>
  )
}
