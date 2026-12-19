import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import VehicleTerminalForm, { VehicleTerminalFormData } from './form'
import type { LabeledOption } from '../../types'

export default function VehicleTerminalsEdit({
  vehicle_terminal,
  trucks,
}: {
  vehicle_terminal: VehicleTerminalFormData & { id: number }
  trucks: LabeledOption[]
}) {
  return (
    <div>
      <Head title="車両端末編集" />
      <PageTitle mb="lg">車両端末編集</PageTitle>
      <VehicleTerminalForm
        initial={vehicle_terminal}
        trucks={trucks}
        url={`/vehicle_terminals/${vehicle_terminal.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </div>
  )
}
