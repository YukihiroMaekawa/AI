import { Head } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import InquiriesIndexView, { Inquiry, InquiryFilters } from './indexView'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・ページ移動）を担当し、描画は View に委ねる
export default function InquiriesIndex({
  inquiries,
  pagination,
  statuses,
  categories,
  unhandled_count,
  filters,
}: {
  inquiries: Inquiry[]
  pagination: Pagination
  statuses: ValueOption[]
  categories: ValueOption[]
  unhandled_count: number
  filters: InquiryFilters
}) {
  const permissions = useScreenPermissions('inquiries')
  const { form, setForm, search, movePage } = useListSearch('/inquiries', filters)

  return (
    <>
      <Head title="問い合わせ一覧" />
      <InquiriesIndexView
        permissions={permissions}
        inquiries={inquiries}
        pagination={pagination}
        statuses={statuses}
        categories={categories}
        unhandledCount={unhandled_count}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onPageChange={movePage}
      />
    </>
  )
}
