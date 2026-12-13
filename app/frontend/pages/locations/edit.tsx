import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import LocationForm, { LocationFormData } from './form'
import type { LabeledOption } from '../../types'

export default function LocationEdit({
  location,
  warehouses,
}: {
  location: LocationFormData & { id: number }
  warehouses: LabeledOption[]
}) {
  return (
    <div>
      <Head title="ロケーション編集" />
      <PageTitle mb="lg">ロケーション編集</PageTitle>
      <LocationForm
        initial={location}
        warehouses={warehouses}
        url={`/locations/${location.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
