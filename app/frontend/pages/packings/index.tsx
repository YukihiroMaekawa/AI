import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import PackingListView, { PackingOrderRow, PackingResult } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useBulkSelection } from '../../lib/useBulkSelection'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 選択状態と箱割りの実行を担当し、描画は View に委ねる
export default function PackingList({
  orders,
  pagination,
  result,
}: {
  orders: PackingOrderRow[]
  pagination: Pagination
  result: PackingResult | null
}) {
  const permissions = useScreenPermissions('packings')
  const { selectedIds, toggle, toggleAll, allSelected, isSelectable } = useBulkSelection(
    orders,
    (o) => o.packable,
  )

  const packOne = (id: number) => router.post(`/packings/${id}/pack`)

  const unpack = (order: PackingOrderRow) => {
    confirmAction(
      `${order.order_number} の箱割りを取り消しますか？引当済みの状態に戻ります。`,
      () => router.post(`/packings/${order.id}/unpack`),
    )
  }

  // ページ移動では選択状態を保持する（一括箱割りはページを跨いで選択できる）
  const movePage = (page: number) => {
    router.get('/packings', { page }, { preserveState: true })
  }

  const bulkPack = () => router.post('/packings/bulk', { order_ids: selectedIds })

  return (
    <>
      <Head title="箱割り" />
      <PackingListView
        permissions={permissions}
        orders={orders}
        pagination={pagination}
        result={result}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onPackOne={packOne}
        onBulkPack={bulkPack}
        onPageChange={movePage}
        onUnpack={unpack}
      />
    </>
  )
}
