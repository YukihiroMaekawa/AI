import { Head, router, useForm } from '@inertiajs/react'
import CustomerShowView, { CustomerDetail, PointAdjustmentForm } from './showView'
import { baseErrText } from '../../lib/format'
import type { Pagination } from '../../types'
import type { PendingPointAdjustmentRequest } from './show/types'

// コンテナコンポーネント: ポイント履歴のページ移動とポイント手動増減の
// フォーム状態・送信を担当し、描画は View に委ねる
export default function CustomerShow({
  customer,
  pending_point_adjustment_requests,
  pagination,
}: {
  customer: CustomerDetail
  pending_point_adjustment_requests: PendingPointAdjustmentRequest[]
  pagination: Pagination
}) {
  const movePage = (page: number) => {
    router.get(`/customers/${customer.id}`, { page }, { preserveState: false })
  }

  const form = useForm<PointAdjustmentForm>({
    direction: 'increase',
    points: '',
    reason: '',
  })
  form.transform((data) => ({ point_adjustment: data }))

  const submitAdjustment = () => {
    router.get(`/customers/${customer.id}/point_adjustment/new`, {
      point_adjustment: form.data,
    })
  }

  return (
    <>
      <Head title={`顧客 ${customer.code}`} />
      <CustomerShowView
        customer={customer}
        pendingRequests={pending_point_adjustment_requests}
        pagination={pagination}
        onPageChange={movePage}
        adjustment={form.data}
        adjustmentError={baseErrText(form.errors)}
        adjustmentProcessing={form.processing}
        onAdjustmentChange={(field, value) => form.setData(field, value)}
        onAdjustmentSubmit={submitAdjustment}
      />
    </>
  )
}
