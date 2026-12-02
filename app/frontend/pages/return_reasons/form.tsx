import { useMasterForm } from '../../lib/useMasterForm'
import ReturnReasonFormView, { ReturnReasonFormData } from './formView'

export type { ReturnReasonFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ReturnReasonForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ReturnReasonFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <ReturnReasonFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
