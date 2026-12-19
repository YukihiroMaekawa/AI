import { useMasterForm } from '../../lib/useMasterForm'
import MessageTemplateFormView, { MessageTemplateFormData } from './formView'

export default function MessageTemplateForm({
  initial,
  url,
  method,
  submitLabel,
  backHref,
}: {
  initial: MessageTemplateFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  backHref: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <MessageTemplateFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      backHref={backHref}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
