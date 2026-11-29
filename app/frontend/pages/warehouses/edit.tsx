import { Head } from '@inertiajs/react'
import WarehouseForm, { WarehouseFormData } from './form'

export default function WarehouseEdit({
  warehouse,
}: {
  warehouse: WarehouseFormData & { id: number }
}) {
  return (
    <div>
      <Head title="倉庫編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">倉庫編集</h1>
      <WarehouseForm
        initial={warehouse}
        url={`/warehouses/${warehouse.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
