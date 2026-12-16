import { useMasterForm } from '../../lib/useMasterForm'
import CouponFormView, { CouponFormData } from './formView'
import type { LabeledOption, ValueOption } from '../../types'

export type { CouponFormData } from './formView'

// コンテナコンポーネント: useMasterForm による状態と送信を担当し、描画は View に委ねる
export default function CouponForm({
  initial,
  discountTypes,
  customers,
  couponVariants,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: CouponFormData
  discountTypes: ValueOption[]
  customers: LabeledOption[]
  couponVariants: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <CouponFormView
      data={data}
      errors={errors}
      processing={processing}
      discountTypes={discountTypes}
      customers={customers}
      couponVariants={couponVariants}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
