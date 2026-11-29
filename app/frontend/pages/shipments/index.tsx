import { Head } from '@inertiajs/react'
import ShipmentsIndexView, { ShipmentSummary } from './indexView'

// コンテナコンポーネント: props の受け渡しを担当し、描画は View に委ねる
export default function ShipmentsIndex({
  waiting,
  shipped,
}: {
  waiting: ShipmentSummary[]
  shipped: ShipmentSummary[]
}) {
  return (
    <>
      <Head title="出庫登録" />
      <ShipmentsIndexView waiting={waiting} shipped={shipped} />
    </>
  )
}
