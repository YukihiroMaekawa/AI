import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import InboundScheduleForm, { InboundScheduleFormData } from './form'
import type { LabeledOption } from '../../types'

export default function InboundScheduleNew({
  schedule,
  suppliers,
  warehouses,
  products,
}: {
  schedule: InboundScheduleFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: LabeledOption[]
}) {
  return (
    <div>
      <Head title="入庫予定登録" />
      <PageTitle mb="lg">入庫予定登録</PageTitle>
      <InboundScheduleForm
        initial={schedule}
        suppliers={suppliers}
        warehouses={warehouses}
        products={products}
        url="/inbound_schedules"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
