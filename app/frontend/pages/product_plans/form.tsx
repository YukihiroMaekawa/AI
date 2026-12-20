import { useMasterForm } from '../../lib/useMasterForm'
import ProductPlanFormView, { ProductPlanFormData } from './formView'
import type { LabeledOption, ValueOption } from '../../types'

export type { ProductPlanFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ProductPlanForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
  artists,
  salesTypes,
  ticketIssuanceMethods,
}: {
  initial: ProductPlanFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
  artists: LabeledOption[]
  salesTypes: ValueOption[]
  ticketIssuanceMethods: ValueOption[]
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <ProductPlanFormView
      data={data}
      errors={errors}
      processing={processing}
      artists={artists}
      salesTypes={salesTypes}
      ticketIssuanceMethods={ticketIssuanceMethods}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
