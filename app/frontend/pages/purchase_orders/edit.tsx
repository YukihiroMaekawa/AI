import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import PurchaseOrderForm, {
  PurchaseOrderFormData,
  PurchaseOrderProductOption,
  TaxRateOption,
} from './form'
import type { LabeledOption } from '../../types'

export default function PurchaseOrderEdit({
  purchase_order,
  suppliers,
  warehouses,
  products,
  tax_rates,
}: {
  purchase_order: PurchaseOrderFormData & { id: number; order_number: string }
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: PurchaseOrderProductOption[]
  tax_rates: TaxRateOption[]
}) {
  return (
    <div>
      <Head title="発注編集" />
      <PageTitle mb="lg">発注編集（{purchase_order.order_number}）</PageTitle>
      <PurchaseOrderForm
        initial={purchase_order}
        suppliers={suppliers}
        warehouses={warehouses}
        products={products}
        taxRates={tax_rates}
        url={`/purchase_orders/${purchase_order.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </div>
  )
}
