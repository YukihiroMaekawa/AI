import { useMasterForm } from '../../lib/useMasterForm'
import WarehouseFormView, { WarehouseFormData } from './formView'

export type { WarehouseFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function WarehouseForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: WarehouseFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <WarehouseFormView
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
