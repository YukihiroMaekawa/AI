import { Head, router } from '@inertiajs/react'
import { useEffect, useState } from 'react'
import BatchShowView from './showView'
import { BatchRun } from './indexView'
import { subscribeBatchRuns } from '../../lib/cable'
import { useScreenPermissions } from '../../lib/useScreenPermissions'

// コンテナコンポーネント: バッチの状態遷移を Action Cable で受けて表示へ反映し、
// 描画は View に委ねる（ポーリングは廃止し、配信が届かない環境では初期表示のまま動く）
export default function BatchShow({ batch }: { batch: BatchRun }) {
  const [current, setCurrent] = useState(batch)
  const permissions = useScreenPermissions('batch_runs')

  // 画面遷移・手動更新で新しい props が来たら表示をそちらに合わせる
  useEffect(() => {
    setCurrent(batch)
  }, [batch])

  useEffect(() => {
    return subscribeBatchRuns(
      (updated) => {
        if (updated.id === batch.id) setCurrent(updated)
      },
      // 購読確立のタイミングで最新状態を1回取り直し、購読前の遷移を取りこぼさない
      () => router.reload({ only: ['batch'] }),
    )
  }, [batch.id])

  return (
    <>
      <Head title={`バッチ詳細 #${current.id}`} />
      <BatchShowView
        batch={current}
        onRefresh={() => router.reload({ only: ['batch'] })}
        canRetry={permissions.update}
        onRetry={(rowId) =>
          router.post(`/batch_runs/${current.id}/retry_payment_import_row`, { row_id: rowId })
        }
      />
    </>
  )
}
