import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CodeMasterForm from '../../components/CodeMasterForm'
import type { CodeMasterFormData } from '../../components/CodeMasterFormView'

export default function TourNew({ tour }: { tour: CodeMasterFormData }) {
  return (
    <div>
      <Head title="ツアー登録" />
      <PageTitle mb="lg">ツアー登録</PageTitle>
      <CodeMasterForm
        initial={tour}
        url="/tours"
        method="post"
        submitLabel="登録する"
        path="/tours"
        resourceLabel="ツアー"
      />
    </div>
  )
}
