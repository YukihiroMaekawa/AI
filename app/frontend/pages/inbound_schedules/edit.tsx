import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import InboundScheduleForm, { InboundScheduleFormData } from './form'
import type { LabeledOption } from '../../types'

export default function InboundScheduleEdit({
  schedule,
  suppliers,
  warehouses,
  product_variants: productVariants,
}: {
  schedule: InboundScheduleFormData & { id: number }
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  product_variants: LabeledOption[]
}) {
  return (
    <div>
      <Head title="入庫予定編集" />
      <PageTitle mb="lg">入庫予定編集</PageTitle>
      <InboundScheduleForm
        initial={schedule}
        suppliers={suppliers}
        warehouses={warehouses}
        productVariants={productVariants}
        url={`/inbound_schedules/${schedule.id}`}
        method="patch"
        submitLabel="更新する"
        numberReadOnly
      />
    </div>
  )
}
