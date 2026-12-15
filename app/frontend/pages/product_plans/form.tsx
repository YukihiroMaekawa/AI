import { useMasterForm } from '../../lib/useMasterForm'
import ProductPlanFormView, { ProductPlanFormData } from './formView'

export type { ProductPlanFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ProductPlanForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ProductPlanFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <ProductPlanFormView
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
