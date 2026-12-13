import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import WarehouseForm, { WarehouseFormData } from './form'

export default function WarehouseNew({ warehouse }: { warehouse: WarehouseFormData }) {
  return (
    <div>
      <Head title="倉庫登録" />
      <PageTitle mb="lg">倉庫登録</PageTitle>
      <WarehouseForm initial={warehouse} url="/warehouses" method="post" submitLabel="登録する" />
    </div>
  )
}
