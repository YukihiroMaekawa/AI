import { Head, router, useForm } from '@inertiajs/react'
import CustomerShowView, { CustomerDetail, PointAdjustmentForm } from './showView'
import { confirmAction } from '../../lib/confirm'
import { errText } from '../../lib/format'
import type { Pagination } from '../../types'

// コンテナコンポーネント: ポイント履歴のページ移動とポイント手動増減の
// フォーム状態・送信を担当し、描画は View に委ねる
export default function CustomerShow({
  customer,
  pagination,
}: {
  customer: CustomerDetail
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
    const actionLabel = form.data.direction === 'increase' ? '増やし' : '減らし'
    confirmAction(`ポイントを${form.data.points}pt${actionLabel}ます。よろしいですか？`, () => {
      form.post(`/customers/${customer.id}/point_adjustment`, {
        preserveScroll: true,
        onSuccess: () => form.reset('points', 'reason'),
      })
    })
  }

  return (
    <>
      <Head title={`顧客 ${customer.code}`} />
      <CustomerShowView
        customer={customer}
        pagination={pagination}
        onPageChange={movePage}
        adjustment={form.data}
        adjustmentError={errText(
          (form.errors as Record<string, string | string[] | undefined>).base,
        )}
        adjustmentProcessing={form.processing}
        onAdjustmentChange={(field, value) => form.setData(field, value)}
        onAdjustmentSubmit={submitAdjustment}
      />
    </>
  )
}
