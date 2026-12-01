import { Head } from '@inertiajs/react'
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
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">入庫予定登録</h1>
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
