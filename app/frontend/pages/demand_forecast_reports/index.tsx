import { Head, router, usePage } from '@inertiajs/react'
import DemandForecastIndexView, { type DemandForecastRow } from './indexView'
import type { Pagination, SharedProps } from '../../types'
import { csvExportHref } from '../../lib/csvExportHref'

export default function DemandForecastReportsIndex({
  period_days,
  period_options,
  shortage_only,
  shortage_filter_label,
  empty_message,
  shortage_labels,
  history_from,
  history_to,
  rows,
  pagination,
}: {
  period_days: number
  period_options: { value: number; label: string }[]
  shortage_only: boolean
  shortage_filter_label: string
  empty_message: string
  shortage_labels: Record<string, string>
  history_from: string
  history_to: string
  rows: DemandForecastRow[]
  pagination: Pagination
}) {
  const { auth } = usePage<SharedProps>().props
  const filters = {
    period_days: String(period_days),
    shortage_only: String(shortage_only),
  }
  const visit = (nextFilters: typeof filters) => {
    router.get('/demand_forecast_report', nextFilters, { preserveState: true })
  }

  return (
    <>
      <Head title="需要予測" />
      <DemandForecastIndexView
        periodDays={period_days}
        periodOptions={period_options}
        shortageOnly={shortage_only}
        shortageFilterLabel={shortage_filter_label}
        emptyMessage={empty_message}
        shortageLabels={shortage_labels}
        historyFrom={history_from}
        historyTo={history_to}
        rows={rows}
        pagination={pagination}
        canCreateSuggestions={auth?.permissions.purchase_order_suggestions?.create ?? false}
        exportHref={csvExportHref('/demand_forecast_report', filters)}
        onChangePeriod={(value) => visit({ ...filters, period_days: value })}
        onChangeShortageOnly={(value) => visit({ ...filters, shortage_only: String(value) })}
        onPageChange={(page) =>
          router.get('/demand_forecast_report', { ...filters, page }, { preserveState: true })
        }
      />
    </>
  )
}
