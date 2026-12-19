import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import WarehouseForm, { WarehouseFormData } from './form'
import type { LabeledOption } from '../../types'

export default function WarehouseNew({
  warehouse,
  areas,
}: {
  warehouse: WarehouseFormData
  areas: LabeledOption[]
}) {
  return (
    <div>
      <Head title="倉庫登録" />
      <PageTitle mb="lg">倉庫登録</PageTitle>
      <WarehouseForm
        initial={warehouse}
        areas={areas}
        url="/warehouses"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
