import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import TruckForm, { TruckFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function TruckEdit({
  truck,
  warehouses,
  statuses,
  photo_accept,
}: {
  truck: TruckFormData
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  photo_accept: string
}) {
  return (
    <div>
      <Head title="トラック編集" />
      <PageTitle mb="lg">トラック編集</PageTitle>
      <TruckForm
        initial={truck}
        warehouses={warehouses}
        statuses={statuses}
        photoAccept={photo_accept}
        url={`/trucks/${truck.id}`}
        method="patch"
        submitLabel="更新する"
        vehicleNumberReadOnly
      />
    </div>
  )
}
