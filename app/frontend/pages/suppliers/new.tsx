import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import SupplierForm, { SupplierFormData } from './form'

export default function SupplierNew({ supplier }: { supplier: SupplierFormData }) {
  return (
    <div>
      <Head title="仕入先登録" />
      <PageTitle mb="lg">仕入先登録</PageTitle>
      <SupplierForm initial={supplier} url="/suppliers" method="post" submitLabel="登録する" />
    </div>
  )
}
