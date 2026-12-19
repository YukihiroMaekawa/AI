import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import SupplierForm, { SupplierFormData } from './form'
import type { ValueOption } from '../../types'

export default function SupplierNew({
  supplier,
  closing_day_options,
}: {
  supplier: SupplierFormData
  closing_day_options: ValueOption[]
}) {
  return (
    <div>
      <Head title="仕入先登録" />
      <PageTitle mb="lg">仕入先登録</PageTitle>
      <SupplierForm
        initial={supplier}
        closingDayOptions={closing_day_options}
        url="/suppliers"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
