import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import SalesUnitForm, { type SalesUnitFormData } from './form'

export default function SalesUnitEdit({
  sales_unit,
  tours,
  sale_methods,
}: {
  sales_unit: SalesUnitFormData & { id: number }
  tours: LabeledOption[]
  sale_methods: { value: string; label: string }[]
}) {
  return (
    <div>
      <Head title="販売単位編集" />
      <PageTitle mb="lg">販売単位編集</PageTitle>
      <SalesUnitForm
        initial={sales_unit}
        tours={tours}
        saleMethods={sale_methods}
        url={`/sales_units/${sales_unit.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
