import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import PerformanceForm, { type PerformanceFormData } from './form'

export default function PerformanceEdit({
  performance,
  tours,
  venues,
}: {
  performance: PerformanceFormData & { id: number }
  tours: LabeledOption[]
  venues: LabeledOption[]
}) {
  return (
    <>
      <Head title="公演編集" />
      <PageTitle mb="lg">公演編集</PageTitle>
      <PerformanceForm
        initial={performance}
        tours={tours}
        venues={venues}
        url={`/performances/${performance.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </>
  )
}
