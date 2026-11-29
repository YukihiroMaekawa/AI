import { Head, router } from '@inertiajs/react'
import { useEffect } from 'react'
import BatchShowView from './showView'
import { BatchRun } from './indexView'

// コンテナコンポーネント: 処理中バッチの自動更新（ポーリング）を担当し、描画は View に委ねる
export default function BatchShow({ batch }: { batch: BatchRun }) {
  useEffect(() => {
    if (!batch.running) return
    const timer = setInterval(() => {
      router.reload({ only: ['batch'] })
    }, 3000)
    return () => clearInterval(timer)
  }, [batch.running])

  return (
    <>
      <Head title={`バッチ詳細 #${batch.id}`} />
      <BatchShowView batch={batch} onRefresh={() => router.reload({ only: ['batch'] })} />
    </>
  )
}
