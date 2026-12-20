import { Head, router } from '@inertiajs/react'
import CodeMasterIndexView, {
  type CodeMasterFilters,
  type CodeMasterRecord,
} from '../../components/CodeMasterIndexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'

type SeatRecord = CodeMasterRecord & {
  venue_label: string
  seat_type: string
  row_number: number
  seat_number: number
}

export default function SeatsIndex({
  seats,
  pagination,
  filters,
}: {
  seats: SeatRecord[]
  pagination: Pagination
  filters: CodeMasterFilters
}) {
  const permissions = useScreenPermissions('seats')
  const { form, setForm, search, movePage } = useListSearch('/seats', filters)
  const destroy = (seat: CodeMasterRecord) => {
    confirmAction(`座席「${seat.code}」を削除しますか？`, () => router.delete(`/seats/${seat.id}`))
  }

  return (
    <>
      <Head title="座席マスター" />
      <CodeMasterIndexView
        title="座席マスター"
        path="/seats"
        records={seats}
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
