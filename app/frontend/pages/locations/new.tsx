import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import LocationForm, { LocationFormData } from './form'
import type { LabeledOption } from '../../types'

export default function LocationNew({
  location,
  warehouses,
}: {
  location: LocationFormData
  warehouses: LabeledOption[]
}) {
  return (
    <div>
      <Head title="ロケーション登録" />
      <PageTitle mb="lg">ロケーション登録</PageTitle>
      <LocationForm
        initial={location}
        warehouses={warehouses}
        url="/locations"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
