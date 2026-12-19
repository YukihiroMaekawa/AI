import { useEffect, useState } from 'react'
import { Head, router } from '@inertiajs/react'
import { subscribeTruckTracking } from '../../lib/cable'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import TruckTrackingIndexView, {
  type TrackPoint,
  type Truck,
  type TruckTrackingFilters,
} from './indexView'

export default function TruckTrackingIndex({
  trucks,
  history,
  filters,
  selected_truck_id: selectedTruckId,
  history_enabled: historyEnabled,
  history_error: historyError,
  voice_calls_enabled: voiceCallsEnabled,
}: {
  trucks: Truck[]
  history: TrackPoint[]
  filters: TruckTrackingFilters
  selected_truck_id: number | null
  history_enabled: boolean
  history_error: string | null
  voice_calls_enabled: boolean
}) {
  const [form, setForm] = useState(filters)
  const [liveTrucks, setLiveTrucks] = useState(trucks)
  const permissions = useScreenPermissions('truck_tracking')
  const truckPermissions = useScreenPermissions('trucks')
  const messagePermissions = useScreenPermissions('truck_messages')

  useEffect(() => setForm(filters), [filters])
  useEffect(() => setLiveTrucks(trucks), [trucks])
  useEffect(
    () =>
      subscribeTruckTracking(
        (updatedTruck) =>
          setLiveTrucks((current) =>
            current.map((truck) => (truck.id === updatedTruck.id ? updatedTruck : truck)),
          ),
        () => router.reload({ only: ['trucks'] }),
      ),
    [],
  )

  const search = () => router.get('/truck_tracking', form, { preserveState: true, replace: true })

  return (
    <>
      <Head title="運行管理" />
      <TruckTrackingIndexView
        trucks={liveTrucks}
        history={history}
        filters={form}
        selectedTruckId={selectedTruckId}
        historyEnabled={historyEnabled}
        historyError={historyError}
        permissions={permissions}
        truckUpdateAllowed={truckPermissions.update}
        messageReadAllowed={messagePermissions.read}
        voiceCallsEnabled={voiceCallsEnabled}
        onFiltersChange={setForm}
        onSearch={search}
      />
    </>
  )
}
