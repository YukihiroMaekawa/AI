import { Checkbox, Stack, Textarea } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type MessageTemplateFormData = { content: string; active: boolean }

export default function MessageTemplateFormView({
  data,
  errors,
  processing,
  submitLabel,
  backHref,
  onFieldChange,
  onSubmit,
}: {
  data: MessageTemplateFormData
  errors: Partial<Record<keyof MessageTemplateFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  backHref: string
  onFieldChange: (field: keyof MessageTemplateFormData, value: string | boolean) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <Textarea
          label="定型文"
          value={data.content}
          onChange={(event) => onFieldChange('content', event.target.value)}
          error={errText(errors.content)}
          maxLength={500}
          minRows={3}
          required
        />
        <Checkbox
          label="有効"
          checked={data.active}
          onChange={(event) => onFieldChange('active', event.currentTarget.checked)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref={backHref} />
      </Stack>
    </FormPaper>
  )
}
