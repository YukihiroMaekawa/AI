import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import SalesUnitForm, { type SalesUnitFormData } from './form'

export default function SalesUnitNew({
  sales_unit,
  tours,
  sale_methods,
  seat_type_selection_options,
}: {
  sales_unit: SalesUnitFormData
  tours: LabeledOption[]
  sale_methods: { value: string; label: string }[]
  seat_type_selection_options: { value: boolean; label: string }[]
}) {
  return (
    <div>
      <Head title="販売単位登録" />
      <PageTitle mb="lg">販売単位登録</PageTitle>
      <SalesUnitForm
        initial={sales_unit}
        tours={tours}
        saleMethods={sale_methods}
        seatTypeSelectionOptions={seat_type_selection_options}
        url="/sales_units"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
