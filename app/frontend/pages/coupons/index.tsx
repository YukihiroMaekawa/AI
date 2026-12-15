import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { usePageErrors } from '../../lib/usePageErrors'
import CouponsIndexView, { Coupon, CouponFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import { errText } from '../../lib/format'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function CouponsIndex({
  coupons,
  pagination,
  filters,
}: {
  coupons: Coupon[]
  pagination: Pagination
  filters: CouponFilters
}) {
  const permissions = useScreenPermissions('coupons')
  const { form, setForm, search, movePage } = useListSearch('/coupons', filters)
  const errors = usePageErrors()

  const destroy = (coupon: Coupon) => {
    confirmAction(`クーポン「${coupon.code}」を削除しますか？`, () =>
      router.delete(`/coupons/${coupon.id}`),
    )
  }

  return (
    <>
      <Head title="クーポン" />
      <CouponsIndexView
        permissions={permissions}
        coupons={coupons}
        pagination={pagination}
        form={form}
        errorText={errText(errors.base)}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
