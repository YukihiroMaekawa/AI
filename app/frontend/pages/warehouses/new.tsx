import { Head } from '@inertiajs/react'
import WarehouseForm, { WarehouseFormData } from './form'

export default function WarehouseNew({ warehouse }: { warehouse: WarehouseFormData }) {
  return (
    <div>
      <Head title="倉庫登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">倉庫登録</h1>
      <WarehouseForm initial={warehouse} url="/warehouses" method="post" submitLabel="登録する" />
    </div>
  )
}
