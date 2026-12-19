import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import VehicleTerminalForm, { VehicleTerminalFormData } from './form'
import type { LabeledOption } from '../../types'

export default function VehicleTerminalsNew({
  vehicle_terminal,
  trucks,
}: {
  vehicle_terminal: VehicleTerminalFormData
  trucks: LabeledOption[]
}) {
  return (
    <div>
      <Head title="車両端末登録" />
      <PageTitle mb="lg">車両端末登録</PageTitle>
      <VehicleTerminalForm
        initial={vehicle_terminal}
        trucks={trucks}
        url="/vehicle_terminals"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
