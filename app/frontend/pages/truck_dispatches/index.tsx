import { Head, router } from '@inertiajs/react'
import { useEffect, useState } from 'react'
import { Alert } from '@mantine/core'
import { errText } from '../../lib/format'
import { usePageErrors } from '../../lib/usePageErrors'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import TruckDispatchesIndexView, { DispatchStop, DispatchTruck } from './indexView'

export default function TruckDispatchesIndex({
  delivery_date,
  departure_time: departureTime,
  available_dates,
  stops: proposedStops,
  trucks,
}: {
  delivery_date: string | null
  departure_time: string
  available_dates: string[]
  stops: DispatchStop[]
  trucks: DispatchTruck[]
}) {
  const [stops, setStops] = useState(proposedStops)
  const [selectedDepartureTime, setSelectedDepartureTime] = useState(departureTime)
  useEffect(() => setStops(proposedStops), [proposedStops])
  useEffect(() => setSelectedDepartureTime(departureTime), [departureTime])
  const errors = usePageErrors()
  const permissions = useScreenPermissions('shipments')

  const changeDate = (date: string | null) => {
    router.get('/truck_dispatches', date ? { delivery_date: date } : {}, { preserveState: false })
  }

  const changeTruck = (stopId: number, truckId: number | null) => {
    setStops((current) => {
      const nextOrder =
        truckId === null
          ? null
          : Math.max(
              trucks.find((truck) => truck.id === truckId)?.last_visit_order ?? 0,
              0,
              ...current
                .filter((stop) => stop.truck_id === truckId && stop.id !== stopId)
                .map((stop) => stop.visit_order ?? 0),
            ) + 1
      return current.map((stop) =>
        stop.id === stopId ? { ...stop, truck_id: truckId, visit_order: nextOrder } : stop,
      )
    })
  }

  const moveStop = (stopId: number, direction: -1 | 1) => {
    setStops((current) => {
      const selected = current.find((stop) => stop.id === stopId)
      if (!selected?.truck_id || selected.visit_order === null) return current
      const route = current
        .filter((stop) => stop.truck_id === selected.truck_id)
        .sort((left, right) => (left.visit_order ?? 0) - (right.visit_order ?? 0))
      const index = route.findIndex((stop) => stop.id === stopId)
      const other = route[index + direction]
      if (!other) return current
      return current.map((stop) => {
        if (stop.id === selected.id) return { ...stop, visit_order: other.visit_order }
        if (stop.id === other.id) return { ...stop, visit_order: selected.visit_order }
        return stop
      })
    })
  }

  const confirm = () => {
    router.post('/truck_dispatches/confirm', {
      delivery_date,
      departure_time: selectedDepartureTime,
      assignments: stops
        .filter((stop) => stop.truck_id !== null && stop.visit_order !== null)
        .flatMap((stop) =>
          stop.boxes.map((box) => ({
            box_id: box.id,
            truck_id: stop.truck_id,
            visit_order: stop.visit_order,
          })),
        ),
    })
  }

  const recalculateArrivalWindows = () => {
    if (!delivery_date) return
    router.post('/truck_dispatches/recalculate', {
      delivery_date,
      departure_time: selectedDepartureTime,
    })
  }

  return (
    <>
      <Head title="配車最適化" />
      {errText(errors.base) && <Alert color="red">{errText(errors.base)}</Alert>}
      <TruckDispatchesIndexView
        deliveryDate={delivery_date}
        departureTime={selectedDepartureTime}
        availableDates={available_dates}
        stops={stops}
        trucks={trucks}
        canUpdate={permissions.update}
        onDateChange={changeDate}
        onDepartureTimeChange={setSelectedDepartureTime}
        onTruckChange={changeTruck}
        onMove={moveStop}
        onConfirm={confirm}
        onRecalculate={recalculateArrivalWindows}
      />
    </>
  )
}
