import { Head } from '@inertiajs/react'
import BatchesIndexView, { BatchRun } from './indexView'

// コンテナコンポーネント: 描画は View に委ねる
export default function BatchesIndex({ batches }: { batches: BatchRun[] }) {
  return (
    <>
      <Head title="バッチ管理" />
      <BatchesIndexView batches={batches} />
    </>
  )
}
