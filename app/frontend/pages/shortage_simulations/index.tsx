import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { useEffect } from 'react'
import ShortageSimulationsIndexView, {
  SimulationHistoryEntry,
  SimulationResult,
  SimulationRun,
} from './indexView'
import { subscribeBatchRuns } from '../../lib/cable'

// コンテナコンポーネント: 手動実行の送信と、バッチ完了の配信を受けての
// 再取得を担当し、描画は View に委ねる
export default function ShortageSimulationsIndex({
  run,
  results,
  results_total,
  results_hidden_count,
  history,
  running,
}: {
  run: SimulationRun | null
  results: SimulationResult[]
  results_total: number
  results_hidden_count: number
  history: SimulationHistoryEntry[]
  running: boolean
}) {
  const permissions = useScreenPermissions('shortage_simulations')
  useEffect(() => {
    return subscribeBatchRuns(
      (updated) => {
        // 欠品シミュレーションのバッチが終わったら結果を取り直す
        if (updated.kind === 'shortage_simulation' && !updated.running) {
          router.reload()
        }
      },
      () => router.reload({ only: ['run', 'results', 'history', 'running'] }),
    )
  }, [])

  const execute = () => {
    router.post('/shortage_simulations')
  }

  const selectRun = (runId: string | null) => {
    if (runId) router.get('/shortage_simulations', { run_id: runId })
  }

  return (
    <>
      <Head title="欠品シミュレーション" />
      <ShortageSimulationsIndexView
        permissions={permissions}
        run={run}
        results={results}
        resultsTotal={results_total}
        resultsHiddenCount={results_hidden_count}
        history={history}
        running={running}
        onExecute={execute}
        onSelectRun={selectRun}
      />
    </>
  )
}
