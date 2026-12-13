import { useForm } from '@inertiajs/react'
import CouponFormView, { CouponFormData } from './formView'
import type { LabeledOption, ValueOption } from '../../types'

export type { CouponFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function CouponForm({
  initial,
  discountTypes,
  customers,
  couponProducts,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: CouponFormData
  discountTypes: ValueOption[]
  customers: LabeledOption[]
  couponProducts: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<CouponFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <CouponFormView
      data={data}
      errors={errors}
      processing={processing}
      discountTypes={discountTypes}
      customers={customers}
      couponProducts={couponProducts}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={(field, value) => setData(field, value as CouponFormData[typeof field])}
      onSubmit={submit}
    />
  )
}
