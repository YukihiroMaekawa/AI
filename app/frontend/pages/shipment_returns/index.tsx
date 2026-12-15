import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { usePageErrors } from '../../lib/usePageErrors'
import { errText } from '../../lib/format'
import ShipmentReturnsIndexView, { ShipmentReturn } from './indexView'
import { confirmAction } from '../../lib/confirm'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（在庫戻し・取消・ページ移動）を担当し、描画は View に委ねる
export default function ShipmentReturnsIndex({
  shipment_returns,
  pagination,
}: {
  shipment_returns: ShipmentReturn[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('shipment_returns')
  const errors = usePageErrors()

  const restock = (record: ShipmentReturn) => {
    confirmAction(
      `伝票番号 ${record.slip_number} の箱（全${record.total_quantity}個）を元の棚・ロットへ在庫戻ししますか？戻すと取り消せません（返品取消もできなくなります）。`,
      () => router.post(`/shipment_returns/${record.id}/restock`),
    )
  }

  const cancel = (record: ShipmentReturn) => {
    confirmAction(`伝票番号 ${record.slip_number} の返品登録を取り消しますか？`, () =>
      router.delete(`/shipment_returns/${record.id}`),
    )
  }

  const movePage = (page: number) => {
    router.get('/shipment_returns', { page }, { preserveState: true })
  }

  return (
    <>
      <Head title="返品履歴" />
      <ShipmentReturnsIndexView
        permissions={permissions}
        shipmentReturns={shipment_returns}
        pagination={pagination}
        baseError={errText(errors.base)}
        onRestock={restock}
        onCancel={cancel}
        onPageChange={movePage}
      />
    </>
  )
}
