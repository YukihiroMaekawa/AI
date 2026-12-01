import { useMasterForm } from '../../lib/useMasterForm'
import DisposalReasonFormView, { DisposalReasonFormData } from './formView'

export type { DisposalReasonFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function DisposalReasonForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: DisposalReasonFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <DisposalReasonFormView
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
