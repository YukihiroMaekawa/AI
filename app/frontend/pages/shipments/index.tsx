import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import ShipmentsIndexView, { ShipmentSummary } from './indexView'
import { useBulkSelection } from '../../lib/useBulkSelection'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 選択状態と一括出庫の実行を担当し、描画は View に委ねる
export default function ShipmentsIndex({
  waiting,
  pagination,
  shipped,
  recent_shipped_limit,
}: {
  waiting: ShipmentSummary[]
  pagination: Pagination
  shipped: ShipmentSummary[]
  recent_shipped_limit: number
}) {
  const permissions = useScreenPermissions('shipments')
  const { selectedIds, toggle, toggleAll, allSelected, isSelectable } = useBulkSelection(
    waiting,
    (o) => o.ready,
  )

  // ページ移動では選択状態を保持する（一括出庫はページを跨いで選択できる）
  const movePage = (page: number) => {
    router.get('/shipments', { page }, { preserveState: true })
  }

  const bulkShip = () => router.post('/shipments/bulk', { box_ids: selectedIds })

  return (
    <>
      <Head title="出庫登録" />
      <ShipmentsIndexView
        permissions={permissions}
        waiting={waiting}
        pagination={pagination}
        shipped={shipped}
        recentShippedLimit={recent_shipped_limit}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onBulkShip={bulkShip}
        onPageChange={movePage}
      />
    </>
  )
}
