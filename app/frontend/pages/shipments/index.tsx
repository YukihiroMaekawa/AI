import { Head, router } from '@inertiajs/react'
import ShipmentsIndexView, { ShipmentSummary } from './indexView'
import { useBulkSelection } from '../../lib/useBulkSelection'

// コンテナコンポーネント: 選択状態と一括出庫の実行を担当し、描画は View に委ねる
export default function ShipmentsIndex({
  waiting,
  shipped,
}: {
  waiting: ShipmentSummary[]
  shipped: ShipmentSummary[]
}) {
  const { selectedIds, toggle, toggleAll, allSelected, isSelectable } = useBulkSelection(
    waiting,
    (o) => o.ready,
  )

  const bulkShip = () => router.post('/shipments/bulk', { box_ids: selectedIds })

  return (
    <>
      <Head title="出庫登録" />
      <ShipmentsIndexView
        waiting={waiting}
        shipped={shipped}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onBulkShip={bulkShip}
      />
    </>
  )
}
