import { useEffect, useState } from 'react'
import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { usePageErrors } from '../../lib/usePageErrors'
import TruckMileagesIndexView, {
  type MileageEntry,
  type MileageFilters,
  type TruckMileage,
} from './indexView'

export default function TruckMileagesIndex({
  trucks,
  entries,
  monthly_mileages: monthlyMileages,
  daily_mileages: dailyMileages,
  today,
  filters,
}: {
  trucks: TruckMileage[]
  entries: MileageEntry[]
  monthly_mileages: { id: number; vehicle_number: string; monthly_distance_km: number }[]
  daily_mileages: { truck_id: number; mileage_date: string; distance_km: number }[]
  today: string
  filters: MileageFilters
}) {
  const permissions = useScreenPermissions('truck_mileages')
  const errors = usePageErrors()
  const [form, setForm] = useState(filters)
  const [truckId, setTruckId] = useState(filters.truck_id || String(trucks[0]?.id ?? ''))
  const [initialDistance, setInitialDistance] = useState('')
  const [mileageDate, setMileageDate] = useState(today)
  const [adjustment, setAdjustment] = useState('')
  const [note, setNote] = useState('')

  useEffect(() => setForm(filters), [filters])
  useEffect(() => {
    if (!trucks.some((truck) => String(truck.id) === truckId)) {
      setTruckId(String(trucks[0]?.id ?? ''))
    }
  }, [trucks, truckId])

  const selectedTruck = trucks.find((truck) => String(truck.id) === truckId)
  const search = () => router.get('/truck_mileages', form, { preserveState: true, replace: true })
  const initialize = () =>
    router.post('/truck_mileages/initialize', { truck_id: truckId, distance_km: initialDistance })
  const synchronize = () =>
    router.post('/truck_mileages/synchronize', { truck_id: truckId, mileage_date: mileageDate })
  const adjust = () =>
    router.post('/truck_mileages/adjust', {
      truck_id: truckId,
      mileage_date: mileageDate,
      distance_km: adjustment,
      note,
    })

  return (
    <>
      <Head title="トラック走行距離" />
      <TruckMileagesIndexView
        trucks={trucks}
        entries={entries}
        monthlyMileages={monthlyMileages}
        dailyMileages={dailyMileages}
        filters={form}
        selectedTruck={selectedTruck}
        truckId={truckId}
        mileageDate={mileageDate}
        initialDistance={initialDistance}
        adjustment={adjustment}
        note={note}
        errors={errors}
        permissions={permissions}
        onFiltersChange={setForm}
        onTruckChange={setTruckId}
        onMileageDateChange={setMileageDate}
        onInitialDistanceChange={setInitialDistance}
        onAdjustmentChange={setAdjustment}
        onNoteChange={setNote}
        onSearch={search}
        onInitialize={initialize}
        onSynchronize={synchronize}
        onAdjust={adjust}
      />
    </>
  )
}
