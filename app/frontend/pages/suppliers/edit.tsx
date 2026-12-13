import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import SupplierForm, { SupplierFormData } from './form'

export default function SupplierEdit({
  supplier,
}: {
  supplier: SupplierFormData & { id: number }
}) {
  return (
    <div>
      <Head title="仕入先編集" />
      <PageTitle mb="lg">仕入先編集</PageTitle>
      <SupplierForm
        initial={supplier}
        url={`/suppliers/${supplier.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
