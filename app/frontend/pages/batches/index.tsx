import { Head, router } from '@inertiajs/react'
import { useEffect, useState } from 'react'
import BatchesIndexView, { BatchRun } from './indexView'
import { subscribeBatchRuns } from '../../lib/cable'

// コンテナコンポーネント: バッチの状態遷移を Action Cable で受けて一覧へ反映し、
// 描画は View に委ねる（配信が届かない環境では初期表示のまま動く）
export default function BatchesIndex({ batches }: { batches: BatchRun[] }) {
  const [current, setCurrent] = useState(batches)

  // 画面遷移で新しい props が来たら表示をそちらに合わせる
  useEffect(() => {
    setCurrent(batches)
  }, [batches])

  useEffect(() => {
    return subscribeBatchRuns(
      (updated) => {
        setCurrent((prev) => {
          const exists = prev.some((batch) => batch.id === updated.id)
          if (!exists) return [updated, ...prev]
          return prev.map((batch) => (batch.id === updated.id ? { ...batch, ...updated } : batch))
        })
      },
      // 購読確立のタイミングで最新状態を1回取り直し、購読前の遷移を取りこぼさない
      () => router.reload({ only: ['batches'] }),
    )
  }, [])

  return (
    <>
      <Head title="バッチ管理" />
      <BatchesIndexView batches={current} />
    </>
  )
}
