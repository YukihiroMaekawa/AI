import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import VehicleInspectionItemForm from './form'
import type { VehicleInspectionItemFormData } from './form'

export default function EditVehicleInspectionItem({
  vehicle_inspection_item,
}: {
  vehicle_inspection_item: VehicleInspectionItemFormData
}) {
  return (
    <>
      <Head title="車両点検項目の編集" />
      <PageTitle mb="lg">車両点検項目の編集</PageTitle>
      <VehicleInspectionItemForm
        initial={vehicle_inspection_item}
        url={`/vehicle_inspection_items/${vehicle_inspection_item.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </>
  )
}
