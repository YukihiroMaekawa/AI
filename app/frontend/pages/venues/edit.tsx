import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CodeMasterForm from '../../components/CodeMasterForm'
import type { CodeMasterFormData } from '../../components/CodeMasterFormView'

export default function VenueEdit({ venue }: { venue: CodeMasterFormData & { id: number } }) {
  return (
    <div>
      <Head title="会場編集" />
      <PageTitle mb="lg">会場編集</PageTitle>
      <CodeMasterForm
        initial={venue}
        url={`/venues/${venue.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
        path="/venues"
        resourceLabel="会場"
      />
    </div>
  )
}
