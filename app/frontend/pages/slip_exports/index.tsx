import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import SlipExportListView, { SlipExportRun } from './indexView'

// コンテナコンポーネント: 選択状態と出力の実行を担当し、描画は View に委ねる
export default function SlipExportList({ runs }: { runs: SlipExportRun[] }) {
  const [selectedIds, setSelectedIds] = useState<number[]>([])

  const toggle = (id: number) =>
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]))

  const toggleAll = () => {
    const selectable = runs.filter((r) => !r.exported).map((r) => r.id)
    setSelectedIds((prev) => (prev.length === selectable.length ? [] : selectable))
  }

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
