import { useMasterForm } from '../../lib/useMasterForm'
import ProductFormView, { PackingTypeOption, ProductFormData } from './formView'
import type { LabeledOption } from '../../types'

export type { ProductFormData, PackingTypeOption } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ProductForm({
  initial,
  packingTypes,
  taxRates,
  suppliers,
  unitsPerBox,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ProductFormData
  packingTypes: PackingTypeOption[]
  taxRates: { value: number; label: string }[]
  suppliers: LabeledOption[]
  unitsPerBox: number | null
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <ProductFormView
      data={data}
      errors={errors}
      processing={processing}
      packingTypes={packingTypes}
      taxRates={taxRates}
      suppliers={suppliers}
      unitsPerBox={unitsPerBox}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
