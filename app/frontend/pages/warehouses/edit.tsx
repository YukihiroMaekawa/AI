import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import WarehouseForm, { WarehouseFormData } from './form'

export default function WarehouseEdit({
  warehouse,
}: {
  warehouse: WarehouseFormData & { id: number }
}) {
  return (
    <div>
      <Head title="倉庫編集" />
      <PageTitle mb="lg">倉庫編集</PageTitle>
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
