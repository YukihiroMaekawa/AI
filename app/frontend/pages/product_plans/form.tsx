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
  salesUnits,
  salesTypes,
  ticketIssuanceMethods,
}: {
  initial: ProductPlanFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
  artists: LabeledOption[]
  salesUnits: { id: number; label: string; product_plan_code: string }[]
  salesTypes: ValueOption[]
  ticketIssuanceMethods: ValueOption[]
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )
  const handleFieldChange = (field: keyof ProductPlanFormData, value: string) => {
    if (field === 'sales_unit_id') {
      const selected = salesUnits.find((unit) => String(unit.id) === value)
      setData('sales_unit_id', value)
      if (selected) setData('code', selected.product_plan_code)
      return
    }

    onFieldChange(field, value)
    if (field === 'sales_type' && value === 'ticket') {
      setData('code', '')
      setData('sales_unit_id', '')
    }
    if (field === 'sales_type' && value !== 'ticket') setData('sales_unit_id', '')
  }

  return (
    <ProductPlanFormView
      data={data}
      errors={errors}
      processing={processing}
      artists={artists}
      salesUnits={salesUnits}
      salesTypes={salesTypes}
      ticketIssuanceMethods={ticketIssuanceMethods}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={handleFieldChange}
      onSubmit={submit}
    />
  )
}
