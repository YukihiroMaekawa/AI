import { useEffect, useState } from 'react'
import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { confirmAction } from '../../lib/confirm'
import type { LabeledOption, Pagination, ValueOption } from '../../types'
import TrucksIndexView, { Truck, TruckFilters } from './indexView'

export default function TrucksIndex({
  trucks,
  pagination,
  filters,
  warehouses,
  statuses,
  voice_calls_enabled: voiceCallsEnabled,
}: {
  trucks: Truck[]
  pagination: Pagination
  filters: TruckFilters
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  voice_calls_enabled: boolean
}) {
  const permissions = useScreenPermissions('trucks')
  const [form, setForm] = useState(filters)
  useEffect(() => setForm(filters), [filters])
  const search = () => router.get('/trucks', form, { preserveState: true, replace: true })
  const movePage = (page: number) =>
    router.get('/trucks', { ...form, page }, { preserveState: true })
  const destroy = (truck: Truck) =>
    confirmAction(`トラック「${truck.vehicle_number}」を削除しますか？`, () =>
      router.delete(`/trucks/${truck.id}`),
    )

  return (
    <>
      <Head title="トラックマスター" />
      <TrucksIndexView
        permissions={permissions}
        trucks={trucks}
        pagination={pagination}
        filters={form}
        warehouses={warehouses}
        statuses={statuses}
        voiceCallsEnabled={voiceCallsEnabled}
        onFiltersChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
