import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import PackingListView, { PackingOrderRow, PackingResult } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 選択状態と箱割りの実行を担当し、描画は View に委ねる
export default function PackingList({
  orders,
  result,
}: {
  orders: PackingOrderRow[]
  result: PackingResult | null
}) {
  const [selectedIds, setSelectedIds] = useState<number[]>([])

  const toggle = (id: number) =>
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]))

  const toggleAll = () => {
    const selectable = orders.filter((o) => o.status === 'allocated').map((o) => o.id)
    setSelectedIds((prev) => (prev.length === selectable.length ? [] : selectable))
  }

  const packOne = (id: number) => router.post(`/packings/${id}/pack`)

  const unpack = (order: PackingOrderRow) => {
    confirmAction(`${order.order_number} の箱割りを取り消しますか？引当済みの状態に戻ります。`, () => router.post(`/packings/${order.id}/unpack`))
  }

  const bulkPack = () => router.post('/packings/bulk', { order_ids: selectedIds })

  return (
    <>
      <Head title="箱割り" />
      <PackingListView
        orders={orders}
        result={result}
        selectedIds={selectedIds}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onPackOne={packOne}
        onBulkPack={bulkPack}
        onUnpack={unpack}
      />
    </>
  )
}
