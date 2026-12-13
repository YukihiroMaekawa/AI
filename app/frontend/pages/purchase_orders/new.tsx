import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import PurchaseOrderForm, {
  PurchaseOrderFormData,
  PurchaseOrderProductOption,
  TaxRateOption,
} from './form'
import type { LabeledOption } from '../../types'

export default function PurchaseOrderNew({
  purchase_order,
  suppliers,
  warehouses,
  products,
  tax_rates,
}: {
  purchase_order: PurchaseOrderFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: PurchaseOrderProductOption[]
  tax_rates: TaxRateOption[]
}) {
  return (
    <div>
      <Head title="発注登録" />
      <PageTitle mb="lg">発注登録</PageTitle>
      <PurchaseOrderForm
        initial={purchase_order}
        suppliers={suppliers}
        warehouses={warehouses}
        products={products}
        taxRates={tax_rates}
        url="/purchase_orders"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
