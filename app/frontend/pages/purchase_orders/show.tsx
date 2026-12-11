import { Head, router, usePage } from '@inertiajs/react'
import PurchaseOrderShowView, { PurchaseOrderDetail } from './showView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 状態遷移・削除の通信を担当し、描画は View に委ねる
export default function PurchaseOrderShow({
  purchase_order,
}: {
  purchase_order: PurchaseOrderDetail
}) {
  const { errors } = usePage().props as unknown as { errors?: Record<string, string | string[]> }

  const transition = (action: string, message: string) => {
    confirmAction(message, () => router.post(`/purchase_orders/${purchase_order.id}/${action}`))
  }

  const destroy = () => {
    confirmAction(`発注「${purchase_order.order_number}」を削除しますか？`, () =>
      router.delete(`/purchase_orders/${purchase_order.id}`),
    )
  }

  return (
    <>
      <Head title={`発注詳細 ${purchase_order.order_number}`} />
      <PurchaseOrderShowView
        purchaseOrder={purchase_order}
        errors={errors ?? {}}
        onPlaceOrder={() =>
          transition('place_order', `発注「${purchase_order.order_number}」を発注済にしますか？`)
        }
        onComplete={() =>
          transition('complete', `発注「${purchase_order.order_number}」を完了にしますか？`)
        }
        onCancel={() =>
          transition('cancel', `発注「${purchase_order.order_number}」をキャンセルしますか？`)
        }
        onDelete={destroy}
      />
    </>
  )
}
