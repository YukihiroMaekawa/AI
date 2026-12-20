import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import SalesUnitForm, { type SalesUnitFormData } from './form'

export default function SalesUnitNew({
  sales_unit,
  tours,
}: {
  sales_unit: SalesUnitFormData
  tours: LabeledOption[]
}) {
  return (
    <div>
      <Head title="販売単位登録" />
      <PageTitle mb="lg">販売単位登録</PageTitle>
      <SalesUnitForm
        initial={sales_unit}
        tours={tours}
        url="/sales_units"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
