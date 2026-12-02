import { Head, router } from '@inertiajs/react'
import ShipmentReturnsIndexView, { Pagination, ShipmentReturn } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 状態と通信（取消・ページ移動）を担当し、描画は View に委ねる
export default function ShipmentReturnsIndex({
  shipment_returns,
  pagination,
}: {
  shipment_returns: ShipmentReturn[]
  pagination: Pagination
}) {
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
        shipmentReturns={shipment_returns}
        pagination={pagination}
        onCancel={cancel}
        onPageChange={movePage}
      />
    </>
  )
}
