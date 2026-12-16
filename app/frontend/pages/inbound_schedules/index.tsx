import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import InboundSchedulesIndexView, { InboundSchedule, InboundScheduleFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { csvExportHref } from '../../lib/csvExportHref'
import { useListSearch } from '../../lib/useListSearch'
import type { LabeledOption, Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function InboundSchedulesIndex({
  schedules,
  pagination,
  suppliers,
  warehouses,
  product_variants: productVariants,
  statuses,
  filters,
}: {
  schedules: InboundSchedule[]
  pagination: Pagination
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  product_variants: LabeledOption[]
  statuses: ValueOption[]
  filters: InboundScheduleFilters
}) {
  const permissions = useScreenPermissions('inbound_schedules')
  const { form, setForm, search, movePage } = useListSearch('/inbound_schedules', filters)

  const exportHref = csvExportHref('/inbound_schedules', filters)

  const destroy = (schedule: InboundSchedule) => {
    confirmAction(`入庫予定「${schedule.schedule_number}」を削除しますか？`, () =>
      router.delete(`/inbound_schedules/${schedule.id}`),
    )
  }

  return (
    <>
      <Head title="入庫予定一覧" />
      <InboundSchedulesIndexView
        permissions={permissions}
        schedules={schedules}
        pagination={pagination}
        suppliers={suppliers}
        warehouses={warehouses}
        productVariants={productVariants}
        statuses={statuses}
        form={form}
        exportHref={exportHref}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
