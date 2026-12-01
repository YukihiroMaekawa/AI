import { useMasterForm } from '../../lib/useMasterForm'
import SupplierFormView, { SupplierFormData } from './formView'

export type { SupplierFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function SupplierForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: SupplierFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <SupplierFormView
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
