import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import TruckForm, { TruckFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function TruckNew({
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
      <Head title="トラック登録" />
      <PageTitle mb="lg">トラック登録</PageTitle>
      <TruckForm
        initial={truck}
        warehouses={warehouses}
        statuses={statuses}
        photoAccept={photo_accept}
        url="/trucks"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
