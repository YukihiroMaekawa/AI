import { Head } from '@inertiajs/react'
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
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">
        発注編集（{purchase_order.order_number}）
      </h1>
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
