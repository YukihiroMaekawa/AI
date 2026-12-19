import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import SupplierPaymentNoticesIndexView, {
  SupplierPaymentNotice,
  SupplierPaymentNoticeFilters,
} from './indexView'
import { useListSearch } from '../../lib/useListSearch'
import { usePageErrors } from '../../lib/usePageErrors'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { LabeledOption, Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 発行・検索・ページ移動の通信を担当し、描画は View に委ねる
export default function SupplierPaymentNoticesIndex({
  notices,
  pagination,
  suppliers,
  statuses,
  filters,
  default_target_month,
}: {
  notices: SupplierPaymentNotice[]
  pagination: Pagination
  suppliers: LabeledOption[]
  statuses: ValueOption[]
  filters: SupplierPaymentNoticeFilters
  default_target_month: string
}) {
  const permissions = useScreenPermissions('supplier_payment_notices')
  const errors = usePageErrors()
  const { form, setForm, search, movePage } = useListSearch('/supplier_payment_notices', filters)
  const [targetMonth, setTargetMonth] = useState(default_target_month)
  const [issueSupplierId, setIssueSupplierId] = useState('')

  const issue = () => {
    router.post('/supplier_payment_notices', {
      target_month: targetMonth,
      supplier_id: issueSupplierId,
    })
  }

  return (
    <>
      <Head title="請求管理" />
      <SupplierPaymentNoticesIndexView
        permissions={permissions}
        notices={notices}
        pagination={pagination}
        suppliers={suppliers}
        statuses={statuses}
        form={form}
        targetMonth={targetMonth}
        issueSupplierId={issueSupplierId}
        errors={errors}
        onFormChange={setForm}
        onTargetMonthChange={setTargetMonth}
        onIssueSupplierChange={setIssueSupplierId}
        onIssue={issue}
        onSearch={search}
        onPageChange={movePage}
      />
    </>
  )
}
