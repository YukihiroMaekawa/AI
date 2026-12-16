import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CouponForm, { CouponFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function CouponNew({
  coupon,
  discount_types,
  customers,
  coupon_variants: couponVariants,
}: {
  coupon: CouponFormData
  discount_types: ValueOption[]
  customers: LabeledOption[]
  coupon_variants: LabeledOption[]
}) {
  return (
    <div>
      <Head title="クーポン発行" />
      <PageTitle mb="lg">クーポン発行</PageTitle>
      <CouponForm
        initial={coupon}
        discountTypes={discount_types}
        customers={customers}
        couponVariants={couponVariants}
        url="/coupons"
        method="post"
        submitLabel="発行する"
      />
    </div>
  )
}
