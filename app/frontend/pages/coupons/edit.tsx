import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CouponForm, { CouponFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function CouponEdit({
  coupon,
  discount_types,
  customers,
  coupon_variants: couponVariants,
}: {
  coupon: CouponFormData & { id: number }
  discount_types: ValueOption[]
  customers: LabeledOption[]
  coupon_variants: LabeledOption[]
}) {
  return (
    <div>
      <Head title="クーポン編集" />
      <PageTitle mb="lg">クーポン編集</PageTitle>
      <CouponForm
        initial={coupon}
        discountTypes={discount_types}
        customers={customers}
        couponVariants={couponVariants}
        url={`/coupons/${coupon.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
