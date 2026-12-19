import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import StocktakingShowView, { StocktakingDetail } from './showView'
import { confirmAction } from '../../lib/confirm'
import { usePageErrors } from '../../lib/usePageErrors'
import { useScreenPermissions } from '../../lib/useScreenPermissions'

// コンテナコンポーネント: 実数入力の状態と通信を担当し、描画は View に委ねる
export default function StocktakingShow({ stocktaking }: { stocktaking: StocktakingDetail }) {
  const permissions = useScreenPermissions('stocktakings')
  const errors = usePageErrors()
  const [counts, setCounts] = useState<Record<number, string>>(() =>
    Object.fromEntries(
      stocktaking.lines.map((line) => [
        line.id,
        line.counted_quantity === null ? '' : String(line.counted_quantity),
      ]),
    ),
  )

  const linesPayload = () =>
    stocktaking.lines.map((line) => ({
      id: line.id,
      counted_quantity: counts[line.id] ?? '',
    }))

  const save = (onSuccess?: () => void) => {
    router.patch(`/stocktakings/${stocktaking.id}`, { lines: linesPayload() }, { onSuccess })
  }

  // 確定は、入力中の実数を保存してから行う（保存し忘れで古い実数のまま
  // 確定しないため）。未入力や引当割れはサーバー側で止めてエラーを返す
  const complete = () => {
    confirmAction('棚卸しを確定して、差異を在庫へ反映しますか？', () =>
      save(() => router.post(`/stocktakings/${stocktaking.id}/complete`)),
    )
  }

  const cancel = () => {
    confirmAction('棚卸しを取り消しますか？在庫は変わりません。', () =>
      router.post(`/stocktakings/${stocktaking.id}/cancel`),
    )
  }

  return (
    <>
      <Head title={`棚卸し #${stocktaking.id}`} />
      <StocktakingShowView
        permissions={permissions}
        stocktaking={stocktaking}
        counts={counts}
        errors={errors}
        onCountChange={(lineId, value) => setCounts({ ...counts, [lineId]: value })}
        onSave={() => save()}
        onComplete={complete}
        onCancel={cancel}
      />
    </>
  )
}
