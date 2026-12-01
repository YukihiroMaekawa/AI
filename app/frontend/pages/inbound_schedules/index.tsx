import { Head, router } from '@inertiajs/react'
import InboundSchedulesIndexView, {
  InboundSchedule,
  InboundScheduleFilters,
  Pagination,
} from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { LabeledOption } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function InboundSchedulesIndex({
  schedules,
  pagination,
  suppliers,
  warehouses,
  products,
  statuses,
  filters,
}: {
  schedules: InboundSchedule[]
  pagination: Pagination
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: LabeledOption[]
  statuses: { value: string; label: string }[]
  filters: InboundScheduleFilters
}) {
  const { form, setForm, search, movePage } = useListSearch('/inbound_schedules', filters)

  // CSVエクスポートは現在の一覧と同じ（確定済みの）絞り込み条件でダウンロードする
  const exportHref = `/inbound_schedules/export?${new URLSearchParams(filters).toString()}`

  const destroy = (schedule: InboundSchedule) => {
    confirmAction(`入庫予定「${schedule.schedule_number}」を削除しますか？`, () =>
      router.delete(`/inbound_schedules/${schedule.id}`),
    )
  }

  return (
    <>
      <Head title="入庫予定一覧" />
      <InboundSchedulesIndexView
        schedules={schedules}
        pagination={pagination}
        suppliers={suppliers}
        warehouses={warehouses}
        products={products}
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
