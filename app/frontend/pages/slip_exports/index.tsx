import { Head, router } from '@inertiajs/react'
import SlipExportListView, { SlipExportRun } from './indexView'
import type { Pagination } from '../../components/Pager'
import { useBulkSelection } from '../../lib/useBulkSelection'

// コンテナコンポーネント: 選択状態と出力の実行を担当し、描画は View に委ねる
export default function SlipExportList({
  runs,
  pagination,
}: {
  runs: SlipExportRun[]
  pagination: Pagination
}) {
  const { selectedIds, toggle, toggleAll, allSelected, isSelectable } = useBulkSelection(
    runs,
    (r) => r.exportable,
  )

  const exportOne = (id: number) => router.post(`/slip_exports/${id}/export`)

  const bulkExport = () => router.post('/slip_exports/bulk', { packing_run_ids: selectedIds })

  const movePage = (page: number) => {
    router.get('/slip_exports', { page }, { preserveState: true })
  }

  return (
    <>
      <Head title="伝票出力" />
      <SlipExportListView
        runs={runs}
        pagination={pagination}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onExportOne={exportOne}
        onBulkExport={bulkExport}
        onPageChange={movePage}
      />
    </>
  )
}
