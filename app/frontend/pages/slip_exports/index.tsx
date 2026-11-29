import { Head, router } from '@inertiajs/react'
import SlipExportListView, { SlipExportRun } from './indexView'
import { useBulkSelection } from '../../lib/useBulkSelection'

// コンテナコンポーネント: 選択状態と出力の実行を担当し、描画は View に委ねる
export default function SlipExportList({ runs }: { runs: SlipExportRun[] }) {
  const { selectedIds, toggle, toggleAll } = useBulkSelection(runs, (r) => !r.exported)

  const exportOne = (id: number) => router.post(`/slip_exports/${id}/export`)

  const bulkExport = () => router.post('/slip_exports/bulk', { packing_run_ids: selectedIds })

  return (
    <>
      <Head title="伝票出力" />
      <SlipExportListView
        runs={runs}
        selectedIds={selectedIds}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onExportOne={exportOne}
        onBulkExport={bulkExport}
      />
    </>
  )
}
