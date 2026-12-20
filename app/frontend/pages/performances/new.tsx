import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import type { LabeledOption } from '../../types'
import PerformanceForm, { type PerformanceFormData } from './form'

export default function PerformanceNew({
  performance,
  tours,
  venues,
}: {
  performance: PerformanceFormData
  tours: LabeledOption[]
  venues: LabeledOption[]
}) {
  return (
    <>
      <Head title="公演登録" />
      <PageTitle mb="lg">公演登録</PageTitle>
      <PerformanceForm
        initial={performance}
        tours={tours}
        venues={venues}
        url="/performances"
        method="post"
        submitLabel="登録する"
      />
    </>
  )
}
