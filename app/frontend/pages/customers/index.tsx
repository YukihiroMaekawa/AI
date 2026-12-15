import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import CustomersIndexView, { Customer, CustomerFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function CustomersIndex({
  customers,
  pagination,
  filters,
}: {
  customers: Customer[]
  pagination: Pagination
  filters: CustomerFilters
}) {
  const permissions = useScreenPermissions('customers')
  const { form, setForm, search, movePage } = useListSearch('/customers', filters)

  const destroy = (customer: Customer) => {
    confirmAction(`顧客「${customer.name}」を削除しますか？`, () =>
      router.delete(`/customers/${customer.id}`),
    )
  }

  return (
    <>
      <Head title="顧客マスター" />
      <CustomersIndexView
        permissions={permissions}
        customers={customers}
        pagination={pagination}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
