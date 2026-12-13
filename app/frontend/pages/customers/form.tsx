import { useMasterForm } from '../../lib/useMasterForm'
import CustomerFormView, { CustomerFormData } from './formView'

export type { CustomerFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function CustomerForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: CustomerFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <CustomerFormView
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
