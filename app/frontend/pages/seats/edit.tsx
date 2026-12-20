import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import SeatForm, { type SeatFormData } from './form'

export default function SeatEdit({
  seat,
  venues,
}: {
  seat: SeatFormData & { id: number }
  venues: LabeledOption[]
}) {
  return (
    <div>
      <Head title="座席編集" />
      <PageTitle mb="lg">座席編集</PageTitle>
      <SeatForm
        initial={seat}
        venues={venues}
        url={`/seats/${seat.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </div>
  )
}
