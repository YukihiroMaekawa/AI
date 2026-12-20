import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import PurchaseOrderSuggestionsIndexView, { type SuggestionGroup } from './indexView'
import type { LabeledOption } from '../../types'

export default function PurchaseOrderSuggestionsIndex({
  period_days,
  period_options,
  warehouse_id,
  warehouses,
  groups,
  no_history_rows,
  no_supplier_rows,
}: {
  period_days: number
  period_options: { value: number; label: string }[]
  warehouse_id: string
  warehouses: LabeledOption[]
  groups: SuggestionGroup[]
  no_history_rows: { sku: string; product_name: string }[]
  no_supplier_rows: { sku: string; product_name: string }[]
}) {
  const [processing, setProcessing] = useState(false)
  const visit = (next: { period_days: string; warehouse_id: string }) =>
    router.get('/purchase_order_suggestions', next, { preserveState: true, replace: true })

  return (
    <>
      <Head title="発注提案" />
      <PurchaseOrderSuggestionsIndexView
        periodDays={period_days}
        periodOptions={period_options}
        warehouseId={warehouse_id}
        warehouses={warehouses}
        groups={groups}
        noHistoryRows={no_history_rows}
        noSupplierRows={no_supplier_rows}
        processing={processing}
        onChangePeriod={(value) => visit({ period_days: value, warehouse_id })}
        onChangeWarehouse={(value) =>
          visit({ period_days: String(period_days), warehouse_id: value })
        }
        onCreateDraft={(supplierId) =>
          router.post(
            '/purchase_order_suggestions',
            { supplier_id: supplierId, warehouse_id, period_days },
            { onStart: () => setProcessing(true), onFinish: () => setProcessing(false) },
          )
        }
      />
    </>
  )
}
