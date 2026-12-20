import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CodeMasterForm from '../../components/CodeMasterForm'
import type { CodeMasterFormData } from '../../components/CodeMasterFormView'

export default function TourEdit({ tour }: { tour: CodeMasterFormData & { id: number } }) {
  return (
    <div>
      <Head title="ツアー編集" />
      <PageTitle mb="lg">ツアー編集</PageTitle>
      <CodeMasterForm
        initial={tour}
        url={`/tours/${tour.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
        path="/tours"
        resourceLabel="ツアー"
      />
    </div>
  )
}
