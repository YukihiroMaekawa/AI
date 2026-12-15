import { useMasterForm } from '../../lib/useMasterForm'
import InquiryFormView, { InquiryFormData } from './formView'
import type { ValueOption } from '../../types'

export type { InquiryFormData } from './formView'

// コンテナコンポーネント: useMasterForm による状態と送信を担当し、描画は View に委ねる
export default function InquiryForm({
  initial,
  categories,
  showBody,
  url,
  method,
  submitLabel,
  backHref,
}: {
  initial: InquiryFormData
  categories: ValueOption[]
  showBody: boolean
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  backHref: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <InquiryFormView
      data={data}
      errors={errors}
      processing={processing}
      categories={categories}
      showBody={showBody}
      submitLabel={submitLabel}
      backHref={backHref}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
