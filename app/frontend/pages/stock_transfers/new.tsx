import { Head, router } from '@inertiajs/react'
import { usePageErrors } from '../../lib/usePageErrors'
import { errText } from '../../lib/format'
import { useState } from 'react'
import StockTransferNewView, { DestinationSelection, SourceSelection } from './newView'
import { confirmAction } from '../../lib/confirm'
import type { LabeledOption } from '../../types'

type SourceIds = {
  warehouse_id: number | null
  location_id: number | null
  shelf_id: number | null
  stock_id: number | null
}
type DestinationIds = {
  warehouse_id: number | null
  location_id: number | null
  shelf_id: number | null
}

const toId = (value: string): number | null => (value === '' ? null : Number(value))

// コンテナコンポーネント: 選択状態の遷移と通信（絞り込みの再取得・移動の実行）を
// 担当し、描画は View に委ねる。選択肢の絞り込みと移動可能量はサーバー側が決める
export default function StockTransferNew({
  warehouses,
  source,
  destination,
}: {
  warehouses: LabeledOption[]
  source: SourceSelection
  destination: DestinationSelection
}) {
  const errors = usePageErrors()
  const [quantity, setQuantity] = useState<number | string>('')

  const sourceIds: SourceIds = {
    warehouse_id: source.warehouse_id,
    location_id: source.location_id,
    shelf_id: source.shelf_id,
    stock_id: source.stock_id,
  }
  const destinationIds: DestinationIds = {
    warehouse_id: destination.warehouse_id,
    location_id: destination.location_id,
    shelf_id: destination.shelf_id,
  }

  // 選択が変わるたびにサーバーへ問い合わせ、絞り込んだ選択肢を受け取る。
  // 数量の入力途中で再取得しても入力が消えないよう、状態は保持する
  const visit = (nextSource: SourceIds, nextDestination: DestinationIds) => {
    router.get(
      '/stock_transfers/new',
      {
        source_warehouse_id: nextSource.warehouse_id ?? '',
        source_location_id: nextSource.location_id ?? '',
        source_shelf_id: nextSource.shelf_id ?? '',
        source_stock_id: nextSource.stock_id ?? '',
        destination_warehouse_id: nextDestination.warehouse_id ?? '',
        destination_location_id: nextDestination.location_id ?? '',
        destination_shelf_id: nextDestination.shelf_id ?? '',
      },
      { preserveState: true, preserveScroll: true },
    )
  }

  // 上位の選択を変えたら下位の選択はクリアする
  const changeSource = (field: keyof SourceIds, value: string) => {
    const next = { ...sourceIds, [field]: toId(value) }
    if (field === 'warehouse_id') {
      next.location_id = null
      next.shelf_id = null
      next.stock_id = null
    }
    if (field === 'location_id') {
      next.shelf_id = null
      next.stock_id = null
    }
    if (field === 'shelf_id') {
      next.stock_id = null
    }
    visit(next, destinationIds)
  }

  const changeDestination = (field: keyof DestinationIds, value: string) => {
    const next = { ...destinationIds, [field]: toId(value) }
    if (field === 'warehouse_id') {
      next.location_id = null
      next.shelf_id = null
    }
    if (field === 'location_id') {
      next.shelf_id = null
    }
    visit(sourceIds, next)
  }

  const submit = () => {
    confirmAction('この内容で在庫を移動しますか？', () =>
      router.post('/stock_transfers', {
        source_stock_id: source.stock_id,
        destination_shelf_id: destination.shelf_id,
        quantity,
      }),
    )
  }

  const canSubmit =
    source.stock != null && destination.shelf_id != null && quantity !== '' && Number(quantity) >= 1

  return (
    <>
      <Head title="在庫移動" />
      <StockTransferNewView
        warehouses={warehouses}
        source={source}
        destination={destination}
        quantity={quantity}
        baseError={errText(errors.base)}
        canSubmit={canSubmit}
        onSourceChange={changeSource}
        onDestinationChange={changeDestination}
        onQuantityChange={setQuantity}
        onSubmit={submit}
      />
    </>
  )
}
