import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import PurchaseOrderForm, { PurchaseOrderFormData, PurchaseOrderVariantOption } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function PurchaseOrderNew({
  purchase_order,
  suppliers,
  warehouses,
  product_variants: productVariants,
  tax_rates,
}: {
  purchase_order: PurchaseOrderFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  product_variants: PurchaseOrderVariantOption[]
  tax_rates: ValueOption<number>[]
}) {
  return (
    <div>
      <Head title="発注登録" />
      <PageTitle mb="lg">発注登録</PageTitle>
      <PurchaseOrderForm
        initial={purchase_order}
        suppliers={suppliers}
        warehouses={warehouses}
        productVariants={productVariants}
        taxRates={tax_rates}
        url="/purchase_orders"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
