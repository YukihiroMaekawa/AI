import { Head, router } from '@inertiajs/react'
import PackingListView, { PackingOrderRow, PackingResult } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useBulkSelection } from '../../lib/useBulkSelection'

// コンテナコンポーネント: 選択状態と箱割りの実行を担当し、描画は View に委ねる
export default function PackingList({
  orders,
  result,
}: {
  orders: PackingOrderRow[]
  result: PackingResult | null
}) {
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

  const bulkPack = () => router.post('/packings/bulk', { order_ids: selectedIds })

  return (
    <>
      <Head title="箱割り" />
      <PackingListView
        orders={orders}
        result={result}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onPackOne={packOne}
        onBulkPack={bulkPack}
        onUnpack={unpack}
      />
    </>
  )
}
