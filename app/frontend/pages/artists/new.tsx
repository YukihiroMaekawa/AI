import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CodeMasterForm from '../../components/CodeMasterForm'
import type { CodeMasterFormData } from '../../components/CodeMasterFormView'

export default function ArtistNew({ artist }: { artist: CodeMasterFormData }) {
  return (
    <div>
      <Head title="アーティスト登録" />
      <PageTitle mb="lg">アーティスト登録</PageTitle>
      <CodeMasterForm
        initial={artist}
        url="/artists"
        method="post"
        submitLabel="登録する"
        path="/artists"
        resourceLabel="アーティスト"
      />
    </div>
  )
}
