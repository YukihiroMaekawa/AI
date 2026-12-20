import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import SeatForm, { type SeatFormData } from './form'

export default function SeatNew({ seat, venues }: { seat: SeatFormData; venues: LabeledOption[] }) {
  return (
    <div>
      <Head title="座席登録" />
      <PageTitle mb="lg">座席登録</PageTitle>
      <SeatForm initial={seat} venues={venues} url="/seats" method="post" submitLabel="登録する" />
    </div>
  )
}
