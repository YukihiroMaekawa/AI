import { Head, router } from '@inertiajs/react'
import CodeMasterIndexView, {
  type CodeMasterFilters,
  type CodeMasterRecord,
} from '../../components/CodeMasterIndexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'

export default function VenuesIndex({
  venues,
  pagination,
  filters,
}: {
  venues: CodeMasterRecord[]
  pagination: Pagination
  filters: CodeMasterFilters
}) {
  const permissions = useScreenPermissions('venues')
  const { form, setForm, search, movePage } = useListSearch('/venues', filters)
  const destroy = (venue: CodeMasterRecord) => {
    confirmAction(`会場「${venue.name}」を削除しますか？`, () =>
      router.delete(`/venues/${venue.id}`),
    )
  }

  return (
    <>
      <Head title="会場マスター" />
      <CodeMasterIndexView
        title="会場マスター"
        path="/venues"
        records={venues}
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
