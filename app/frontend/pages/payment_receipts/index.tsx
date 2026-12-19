import { Head } from '@inertiajs/react'
import PaymentReceiptsIndexView, { PaymentReceipt, PaymentReceiptFilters } from './indexView'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination, ValueOption } from '../../types'

export default function PaymentReceiptsIndex({
  receipts,
  pagination,
  filters,
  payment_methods: paymentMethods,
  match_statuses: matchStatuses,
}: {
  receipts: PaymentReceipt[]
  pagination: Pagination
  filters: PaymentReceiptFilters
  payment_methods: ValueOption[]
  match_statuses: ValueOption[]
}) {
  const { form, setForm, search, movePage } = useListSearch('/payment_receipts', filters)

  return (
    <>
      <Head title="入金一覧" />
      <PaymentReceiptsIndexView
        receipts={receipts}
        pagination={pagination}
        paymentMethods={paymentMethods}
        matchStatuses={matchStatuses}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onPageChange={movePage}
      />
    </>
  )
}
