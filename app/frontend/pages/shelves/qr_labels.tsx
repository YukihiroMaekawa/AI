import { Head } from '@inertiajs/react'
import ShelfQrLabelsView, { ShelfQrLabel } from './qrLabelsView'

// コンテナコンポーネント: 印刷の実行を担当し、描画は View に委ねる
export default function ShelfQrLabels({ shelves }: { shelves: ShelfQrLabel[] }) {
  return (
    <>
      <Head title="棚QRラベル" />
      <ShelfQrLabelsView shelves={shelves} onPrint={() => window.print()} />
    </>
  )
}
