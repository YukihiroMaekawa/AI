import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductPlanForm, { ProductPlanFormData } from './form'

import type { LabeledOption, ValueOption } from '../../types'

export default function ProductPlanNew({
  product_plan,
  artists,
  sales_units,
  sales_types,
  ticket_issuance_methods,
}: {
  product_plan: ProductPlanFormData
  artists: LabeledOption[]
  sales_units: { id: number; label: string; product_plan_code: string }[]
  sales_types: ValueOption[]
  ticket_issuance_methods: ValueOption[]
}) {
  return (
    <div>
      <Head title="商品企画登録" />
      <PageTitle mb="lg">商品企画登録</PageTitle>
      <ProductPlanForm
        initial={product_plan}
        artists={artists}
        salesUnits={sales_units}
        salesTypes={sales_types}
        ticketIssuanceMethods={ticket_issuance_methods}
        url="/product_plans"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
