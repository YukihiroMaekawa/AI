import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import InboundScheduleForm, { InboundScheduleFormData } from './form'
import type { LabeledOption } from '../../types'

export default function InboundScheduleNew({
  schedule,
  suppliers,
  warehouses,
  product_variants: productVariants,
}: {
  schedule: InboundScheduleFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  product_variants: LabeledOption[]
}) {
  return (
    <div>
      <Head title="入庫予定登録" />
      <PageTitle mb="lg">入庫予定登録</PageTitle>
      <InboundScheduleForm
        initial={schedule}
        suppliers={suppliers}
        warehouses={warehouses}
        productVariants={productVariants}
        url="/inbound_schedules"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
