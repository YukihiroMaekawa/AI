import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import SupplierForm, { SupplierFormData } from './form'
import type { ValueOption } from '../../types'

export default function SupplierEdit({
  supplier,
  closing_day_options,
}: {
  supplier: SupplierFormData & { id: number }
  closing_day_options: ValueOption[]
}) {
  return (
    <div>
      <Head title="仕入先編集" />
      <PageTitle mb="lg">仕入先編集</PageTitle>
      <SupplierForm
        initial={supplier}
        closingDayOptions={closing_day_options}
        url={`/suppliers/${supplier.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
