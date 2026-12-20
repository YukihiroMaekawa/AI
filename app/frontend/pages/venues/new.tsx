import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CodeMasterForm from '../../components/CodeMasterForm'
import type { CodeMasterFormData } from '../../components/CodeMasterFormView'

export default function VenueNew({ venue }: { venue: CodeMasterFormData }) {
  return (
    <div>
      <Head title="会場登録" />
      <PageTitle mb="lg">会場登録</PageTitle>
      <CodeMasterForm
        initial={venue}
        url="/venues"
        method="post"
        submitLabel="登録する"
        path="/venues"
        resourceLabel="会場"
      />
    </div>
  )
}
