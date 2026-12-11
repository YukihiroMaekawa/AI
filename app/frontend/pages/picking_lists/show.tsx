import { Head } from '@inertiajs/react'
import PickingListView, { PickingListRow, PickingListRun } from './showView'

// コンテナコンポーネント: サーバーが集計したピッキングリストを受け取り、描画は View に委ねる
export default function PickingListShow({
  packing_run,
  rows,
}: {
  packing_run: PickingListRun
  rows: PickingListRow[]
}) {
  return (
    <>
      <Head title="ピッキングリスト" />
      <PickingListView packingRun={packing_run} rows={rows} />
    </>
  )
}
