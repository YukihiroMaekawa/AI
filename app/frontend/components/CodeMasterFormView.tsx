import { Stack, TextInput } from '@mantine/core'
import FormActions from './FormActions'
import FormPaper from './FormPaper'
import { errText } from '../lib/format'

export type CodeMasterFormData = { code: string; name: string }

export default function CodeMasterFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  path,
  resourceLabel,
  onFieldChange,
  onSubmit,
}: {
  data: CodeMasterFormData
  errors: Partial<Record<keyof CodeMasterFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  path: string
  resourceLabel: string
  onFieldChange: (field: keyof CodeMasterFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <TextInput
          label={`${resourceLabel}コード`}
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
        <FormActions submitLabel={submitLabel} processing={processing} backHref={path} />
      </Stack>
    </FormPaper>
  )
}
