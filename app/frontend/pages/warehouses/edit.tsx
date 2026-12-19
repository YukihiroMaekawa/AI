import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import WarehouseForm, { WarehouseFormData } from './form'
import type { LabeledOption } from '../../types'

export default function WarehouseEdit({
  warehouse,
  areas,
}: {
  warehouse: WarehouseFormData & { id: number }
  areas: LabeledOption[]
}) {
  return (
    <div>
      <Head title="倉庫編集" />
      <PageTitle mb="lg">倉庫編集</PageTitle>
      <WarehouseForm
        initial={warehouse}
        areas={areas}
        url={`/warehouses/${warehouse.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
