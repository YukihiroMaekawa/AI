import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CodeMasterForm from '../../components/CodeMasterForm'
import type { CodeMasterFormData } from '../../components/CodeMasterFormView'

export default function ArtistEdit({ artist }: { artist: CodeMasterFormData & { id: number } }) {
  return (
    <div>
      <Head title="アーティスト編集" />
      <PageTitle mb="lg">アーティスト編集</PageTitle>
      <CodeMasterForm
        initial={artist}
        url={`/artists/${artist.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
        path="/artists"
        resourceLabel="アーティスト"
      />
    </div>
  )
}
