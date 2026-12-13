import { Head, router } from '@inertiajs/react'
import CustomerShowView, { CustomerDetail, Pagination } from './showView'

// コンテナコンポーネント: ポイント履歴のページ移動を担当し、描画は View に委ねる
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

  return (
    <>
      <Head title={`顧客 ${customer.code}`} />
      <CustomerShowView customer={customer} pagination={pagination} onPageChange={movePage} />
    </>
  )
}
