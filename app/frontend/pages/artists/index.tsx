import { Head, router } from '@inertiajs/react'
import CodeMasterIndexView, {
  type CodeMasterFilters,
  type CodeMasterRecord,
} from '../../components/CodeMasterIndexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'

export default function ArtistsIndex({
  artists,
  pagination,
  filters,
}: {
  artists: CodeMasterRecord[]
  pagination: Pagination
  filters: CodeMasterFilters
}) {
  const permissions = useScreenPermissions('artists')
  const { form, setForm, search, movePage } = useListSearch('/artists', filters)
  const destroy = (artist: CodeMasterRecord) => {
    confirmAction(`アーティスト「${artist.name}」を削除しますか？`, () =>
      router.delete(`/artists/${artist.id}`),
    )
  }

  return (
    <>
      <Head title="アーティストマスター" />
      <CodeMasterIndexView
        title="アーティストマスター"
        path="/artists"
        records={artists}
        permissions={permissions}
        pagination={pagination}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
