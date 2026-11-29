import { useForm } from '@inertiajs/react'
import ProductFormView, { PackingTypeOption, ProductFormData } from './formView'

export type { ProductFormData, PackingTypeOption } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ProductForm({
  initial,
  packingTypes,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ProductFormData
  packingTypes: PackingTypeOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<ProductFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <ProductFormView
      data={data}
      errors={errors}
      processing={processing}
      packingTypes={packingTypes}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={(field, value) => setData(field, value as ProductFormData[typeof field])}
      onSubmit={submit}
    />
  )
}
