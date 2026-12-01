import { Head } from '@inertiajs/react'
import SupplierForm, { SupplierFormData } from './form'

export default function SupplierNew({ supplier }: { supplier: SupplierFormData }) {
  return (
    <div>
      <Head title="仕入先登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">仕入先登録</h1>
      <SupplierForm initial={supplier} url="/suppliers" method="post" submitLabel="登録する" />
    </div>
  )
}
