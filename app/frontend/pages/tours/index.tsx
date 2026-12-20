import { Head, router } from '@inertiajs/react'
import CodeMasterIndexView, {
  type CodeMasterFilters,
  type CodeMasterRecord,
} from '../../components/CodeMasterIndexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'

export default function ToursIndex({
  tours,
  pagination,
  filters,
}: {
  tours: CodeMasterRecord[]
  pagination: Pagination
  filters: CodeMasterFilters
}) {
  const permissions = useScreenPermissions('tours')
  const { form, setForm, search, movePage } = useListSearch('/tours', filters)
  const destroy = (tour: CodeMasterRecord) => {
    confirmAction(`ツアー「${tour.name}」を削除しますか？`, () =>
      router.delete(`/tours/${tour.id}`),
    )
  }

  return (
    <>
      <Head title="ツアーマスター" />
      <CodeMasterIndexView
        title="ツアーマスター"
        path="/tours"
        records={tours}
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
