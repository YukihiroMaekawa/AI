import { Head } from '@inertiajs/react'
import InboundScheduleForm, { InboundScheduleFormData } from './form'
import type { LabeledOption } from '../../types'

export default function InboundScheduleEdit({
  schedule,
  suppliers,
  warehouses,
  products,
}: {
  schedule: InboundScheduleFormData & { id: number }
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: LabeledOption[]
}) {
  return (
    <div>
      <Head title="入庫予定編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">入庫予定編集</h1>
      <InboundScheduleForm
        initial={schedule}
        suppliers={suppliers}
        warehouses={warehouses}
        products={products}
        url={`/inbound_schedules/${schedule.id}`}
        method="patch"
        submitLabel="更新する"
        numberReadOnly
      />
    </div>
  )
}
