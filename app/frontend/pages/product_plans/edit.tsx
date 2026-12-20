import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductPlanForm, { ProductPlanFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function ProductPlanEdit({
  product_plan,
  artists,
  sales_types,
  ticket_issuance_methods,
}: {
  product_plan: ProductPlanFormData & { id: number }
  artists: LabeledOption[]
  sales_types: ValueOption[]
  ticket_issuance_methods: ValueOption[]
}) {
  return (
    <div>
      <Head title="商品企画編集" />
      <PageTitle mb="lg">商品企画編集</PageTitle>
      <ProductPlanForm
        initial={product_plan}
        artists={artists}
        salesTypes={sales_types}
        ticketIssuanceMethods={ticket_issuance_methods}
        url={`/product_plans/${product_plan.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
